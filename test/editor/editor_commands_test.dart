import 'dart:io';

import 'package:daylight_notebook/core/text/convert.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/l10n/app_localizations_en.dart';
import 'package:daylight_notebook/l10n/app_localizations_ko.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

/// 화면 대신 불린 동작을 적는다.
class FakeHost implements EditorCommandHost {
  FakeHost(this.workspace);

  @override
  final Workspace workspace;
  final calls = <String>[];

  @override
  void newFile() => calls.add('new');
  @override
  void open() => calls.add('open');
  @override
  void importClipboard() => calls.add('clipboard');
  @override
  void reopenClosed() => calls.add('reopen');
  @override
  void save(EditorDocument doc, {bool saveAs = false}) => calls.add(saveAs ? 'saveAs' : 'save');
  @override
  void close(EditorDocument doc) => calls.add('close');
  @override
  void saveAll() => calls.add('saveAll');
  @override
  void closeOthers(EditorDocument keep) => calls.add('closeOthers');
  @override
  void toggleWordWrap() => calls.add('wordWrap');
  @override
  bool get canFullScreen => true;
  @override
  void toggleFullScreen() => calls.add('fullScreen');
  @override
  void convert(EditorDocument doc, TextConversion conversion) => calls.add('convert ${conversion.name}');
  @override
  void showHashes(EditorDocument doc) => calls.add('hashes');
  @override
  void goToLine(EditorDocument doc) => calls.add('goToLine');
  @override
  void findInFolder() => calls.add('findInFolder');
  @override
  void formatDocument(EditorDocument doc, {bool compact = false}) => calls.add(compact ? 'compact' : 'format');
  @override
  void zoomIn() => calls.add('zoomIn');
  @override
  void zoomOut() => calls.add('zoomOut');
  @override
  void zoomReset() => calls.add('zoomReset');
  @override
  void openSettings() => calls.add('settings');
  @override
  void openCommandPalette() => calls.add('palette');
  @override
  void quickOpen() => calls.add('quickOpen');
  @override
  void openFolder() => calls.add('openFolder');
  @override
  void toggleSidebar() => calls.add('toggleSidebar');
  @override
  void moveToOtherPane() => calls.add('moveToOtherPane');
  @override
  void focusOtherPane() => calls.add('focusOtherPane');
  @override
  void reopenAs(EditorDocument doc, {required bool hex}) => calls.add(hex ? 'hex' : 'text');
  @override
  void compareWith(EditorDocument doc) => calls.add('compare');
  @override
  void toggleWhitespace() => calls.add('whitespace');
  @override
  void toggleLineEnds() => calls.add('lineEnds');
  @override
  void revealInFolder(EditorDocument doc) => calls.add('reveal');
  @override
  void copyPath(EditorDocument doc) => calls.add('copyPath');
  @override
  void openTerminal() => calls.add('terminal');
  @override
  void showShortcuts() => calls.add('shortcuts');
  @override
  void copyBookmarkedLines(EditorDocument doc) => calls.add('copyBookmarks');
}

void main() {
  late Directory root;
  late Workspace ws;
  late FakeHost host;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_commands_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    host = FakeHost(ws);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  group('registry', () {
    test('no two commands share a key, on macOS or elsewhere', () {
      ws.fromClipboard('# md'); // 모든 명령이 켜진 상태
      final commands = editorCommands(host);
      expect(commands.conflicts(mac: true), isEmpty);
      expect(commands.conflicts(mac: false), isEmpty);
    });

    test('every command has a name in both languages', () {
      final commands = editorCommands(host);
      for (final l10n in [AppLocalizationsKo(), AppLocalizationsEn()]) {
        for (final c in commands.all) {
          expect(c.label(l10n), isNotEmpty, reason: c.id);
        }
      }
    });

    test('keys are written per platform: ⌘ on macOS, Ctrl elsewhere', () {
      final commands = editorCommands(host);
      final l10n = AppLocalizationsEn();
      expect(commands.tooltip(CommandIds.saveAs, l10n, mac: true), 'Save As… (⇧⌘S)');
      expect(commands.tooltip(CommandIds.saveAs, l10n, mac: false), 'Save As… (Ctrl+Shift+S)');
      // Ctrl+G 는 macOS 에서도 Control 이다.
      expect(commands[CommandIds.goToLine].primaryKey(mac: true)!.label(mac: true), '⌃G');
      final replace = commands[CommandIds.replace];
      expect([for (final k in replace.keysFor(mac: true)) k.label(mac: true)], ['⌥⌘F']);
      expect([for (final k in replace.keysFor(mac: false)) k.label(mac: false)], ['Ctrl+Alt+F', 'Ctrl+H']);
    });

    test('without a document, document commands are off and do not take their keys', () {
      final commands = editorCommands(host);
      expect(commands[CommandIds.save].enabled, isFalse);
      expect(commands[CommandIds.find].enabled, isFalse);
      expect(commands[CommandIds.reopenClosed].enabled, isFalse);
      final keys = commands.shortcuts(mac: true).keys.cast<SingleActivator>();
      bool has(LogicalKeyboardKey k, {bool shift = false}) =>
          keys.any((a) => a.trigger == k && a.meta && a.shift == shift);
      expect(has(LogicalKeyboardKey.keyN), isTrue);
      expect(has(LogicalKeyboardKey.keyS), isFalse);
      expect(has(LogicalKeyboardKey.keyF), isFalse);
    });

    test('commands run the host action on the active document', () {
      ws.newFile();
      final commands = editorCommands(host);
      for (final id in [
        CommandIds.newFile,
        CommandIds.save,
        CommandIds.saveAs,
        CommandIds.goToLine,
        CommandIds.zoomIn,
      ]) {
        commands[id].run();
      }
      expect(host.calls, ['new', 'save', 'saveAs', 'goToLine', 'zoomIn']);
    });

    test('Markdown preview is on only for Markdown, and toggles it', () {
      ws.newFile();
      expect(editorCommands(host)[CommandIds.markdownPreview].enabled, isFalse);
      final md = ws.newFile()..chooseLanguage(FileLanguage.byId('markdown')!);
      final commands = editorCommands(host);
      expect(commands[CommandIds.markdownPreview].enabled, isTrue);
      commands[CommandIds.markdownPreview].run();
      expect(md.preview, isTrue);
    });

    test('an unknown id is an error', () {
      expect(() => editorCommands(host)['nope'], throwsArgumentError);
      expect(editorCommands(host).maybe('nope'), isNull);
    });
  });

  group('menus', () {
    final l10n = AppLocalizationsKo();
    EditorMenuState state({List<String> recent = const []}) =>
        EditorMenuState(commands: editorCommands(host), recent: recent, openRecent: (_) {});

    PlatformMenuItem itemNamed(List<PlatformMenu> menus, String label) {
      PlatformMenuItem? walk(List<PlatformMenuItem> items) {
        for (final i in items) {
          if (i.label == label) return i;
          if (i is PlatformMenu) {
            final found = walk(i.menus);
            if (found != null) return found;
          }
          if (i is PlatformMenuItemGroup) {
            final found = walk(i.members);
            if (found != null) return found;
          }
        }
        return null;
      }

      return walk(menus)!;
    }

    test('file, edit and view menus; document actions are disabled without a document', () {
      final menus = buildEditorMenus(l10n, state());
      expect([for (final m in menus) m.label], ['파일', '편집', '보기']);
      expect(itemNamed(menus, '저장').onSelected, isNull);
      expect(itemNamed(menus, '저장').shortcut, isNull);
      expect(itemNamed(menus, '새 파일').onSelected, isNotNull);
      expect(itemNamed(menus, '최근 파일 없음'), isNotNull);
    });

    test('with a document, save has the same key as the screen; recent files are listed by name and folder', () {
      ws.newFile();
      final menus = buildEditorMenus(l10n, state(recent: ['/Users/me/notes/todo.md']));
      final save = itemNamed(menus, '저장');
      expect(save.shortcut, isA<SingleActivator>().having((a) => a.meta, 'meta', isTrue));
      expect((save.shortcut! as SingleActivator).trigger, LogicalKeyboardKey.keyS);
      save.onSelected!();
      expect(host.calls, ['save']);
      expect(itemNamed(menus, 'todo.md — notes'), isNotNull);
      expect(itemNamed(menus, l10n.menuToggleFold).onSelected, isNotNull);
    });

    test('every command but settings is in a menu (settings lives in the app menu)', () {
      final menus = buildEditorMenus(l10n, state());
      for (final c in editorCommands(host).all) {
        // 전체 화면은 macOS 창 메뉴의 OS 항목이 맡는다 (app_menu_bar.dart).
        if (c.id == CommandIds.settings || c.id == CommandIds.toggleFullScreen) continue;
        expect(itemNamed(menus, c.label(l10n)), isNotNull, reason: c.id);
      }
    });
  });
}
