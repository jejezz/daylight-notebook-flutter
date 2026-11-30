import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/commands/command.dart';
import 'package:daylight_notebook/editor/edit_ops.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_shortcuts.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'word_complete_test.dart' show typeLikeIme;

import '../support/temp_dir.dart';

/// 블록 아래로 넓히기 명령.
Command editorCommandsForTest() =>
    editorCommands(_Host(Workspace(copies: SaveCopies(Directory.systemTemp))))[CommandIds.blockDown];

class _Host extends Fake implements EditorCommandHost {
  _Host(this.workspace);
  @override
  final Workspace workspace;
  @override
  bool get canFullScreen => false;
}

void main() {
  group('key map', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('Windows and Linux: Ctrl moves by word, Home/End by line; macOS keeps the defaults', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      const b = AppShortcutsBuilder();
      expect(b.build(CodeShortcutType.cursorMoveWordBoundaryForward), [
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true),
      ]);
      expect(b.build(CodeShortcutType.cursorMoveLineStart), [const SingleActivator(LogicalKeyboardKey.home)]);
      expect(b.build(CodeShortcutType.selectionExtendWordBoundaryBackward), [
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true, shift: true),
      ]);
      expect(b.build(CodeShortcutType.undo), DefaultCodeShortcutsActivatorsBuilder().build(CodeShortcutType.undo));
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(
        b.build(CodeShortcutType.cursorMoveWordBoundaryForward),
        DefaultCodeShortcutsActivatorsBuilder().build(CodeShortcutType.cursorMoveWordBoundaryForward),
      );
    });
  });

  group('extendBlock', () {
    EditorDocument doc(String text) {
      final d = EditorDocument(
        id: 'd',
        untitledNumber: 1,
        text: text,
        format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
      );
      addTearDown(d.dispose);
      return d;
    }

    test('starts at the cursor and keeps its anchor; left stops at 0, right at the longest line', () {
      final d = doc('abcd\nab\nabcdef');
      d.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
      extendBlock(d, AxisDirection.down);
      extendBlock(d, AxisDirection.down);
      extendBlock(d, AxisDirection.right);
      var b = d.controller.blockSelection.value!;
      expect((b.baseIndex, b.baseColumn, b.extentIndex, b.extentColumn), (0, 1, 2, 2));
      expect((d.controller.selection.extentIndex, d.controller.selection.extentOffset), (2, 2));
      for (var i = 0; i < 10; i++) {
        extendBlock(d, AxisDirection.right);
      }
      expect(d.controller.blockSelection.value!.extentColumn, 6);
      for (var i = 0; i < 10; i++) {
        extendBlock(d, AxisDirection.left);
      }
      b = d.controller.blockSelection.value!;
      expect((b.baseColumn, b.extentColumn), (1, 0));
      extendBlock(d, AxisDirection.down);
      expect(d.controller.blockSelection.value!.extentIndex, 2, reason: 'stays on the last line');
    });

    test('starts from an existing selection', () {
      final d = doc('abc\nabc');
      d.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 2);
      extendBlock(d, AxisDirection.down);
      final b = d.controller.blockSelection.value!;
      expect((b.baseIndex, b.baseColumn, b.extentIndex, b.extentColumn), (0, 0, 1, 2));
    });
  });

  group('in the editor', () {
    late Directory root;
    late Workspace ws;
    late EditorSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await EditorSettings.load();
      root = Directory.systemTemp.createTempSync('dn_block_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<EditorDocument> open(WidgetTester tester, String text) async {
      final doc = ws.newFile();
      doc.controller.text = text;
      await tester.pumpWidget(
        EditorSettingsScope(
          settings: settings,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WorkspaceScreen(workspace: ws, onAbout: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      doc.focusNode.requestFocus();
      doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
      await tester.pump();
      return doc;
    }

    Future<void> chord(WidgetTester tester, List<LogicalKeyboardKey> modifiers, LogicalKeyboardKey key) async {
      for (final m in modifiers) {
        await tester.sendKeyDownEvent(m);
      }
      await tester.sendKeyEvent(key);
      for (final m in modifiers.reversed) {
        await tester.sendKeyUpEvent(m);
      }
      await tester.pump();
    }

    testWidgets('macOS: ⌥⇧⌘ arrows make a block, and typing goes into every line', (tester) async {
      final doc = await open(tester, 'aa\nbb\ncc');
      const mods = [LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.altLeft, LogicalKeyboardKey.shiftLeft];
      await chord(tester, mods, LogicalKeyboardKey.arrowDown);
      await chord(tester, mods, LogicalKeyboardKey.arrowDown);
      expect(doc.controller.blockSelection.value?.extentIndex, 2);
      await typeLikeIme(tester, '>');
      expect(doc.controller.text, '>aa\n>bb\n>cc');
      await tester.pump(const Duration(milliseconds: 600));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('Windows: Ctrl+→ moves by a word; Alt+Shift+↓ makes a block', (tester) async {
      final doc = await open(tester, 'one two\nthree');
      await chord(tester, [LogicalKeyboardKey.controlLeft], LogicalKeyboardKey.arrowRight);
      expect(doc.controller.selection.extentOffset, isNot(0));
      expect(doc.controller.selection.extentOffset, lessThan(7), reason: 'a word, not the line end');
      // 블록 선택 키는 화면 단축키 표가 정한다 (그 표는 이 컴퓨터의 OS 를 따르므로 등록부로 본다).
      final keys = [
        for (final k in editorCommandsForTest().keysFor(mac: false))
          (k.key, k.activator(mac: false).alt, k.activator(mac: false).shift, k.activator(mac: false).control),
      ];
      expect(keys, [(LogicalKeyboardKey.arrowDown, true, true, false)]);
      await tester.pump(const Duration(milliseconds: 600));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });
}
