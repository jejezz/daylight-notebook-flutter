// 모두 저장(F-01), 다른 탭 모두 닫기(F-02), 주석 전환(E-03), 줄 바꿈(V-03).

import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;
  late List<String?> answers;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_feat_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    answers = [];
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  /// 저장 창은 [answers] 를 차례로 돌려준다 (null 은 취소).
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(
          workspace: ws,
          onAbout: () {},
          pickSave: (_, _) async {
            final name = answers.removeAt(0);
            return name == null ? null : FileSaveLocation('${root.path}/$name');
          },
        ),
      ),
    ),
  );
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  /// 파일 입출력은 실제 시간이 필요하다: [done] 이 될 때까지 흘려보낸다.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(done(), isTrue);
    await settle(tester);
  }

  Finder key(String name) => find.byKey(ValueKey(name));
  EditorCommandHost host(WidgetTester tester) =>
      tester.state(find.byType(WorkspaceScreen)) as EditorCommandHost;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey k, {bool shift = false, bool alt = false}) async {
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    final held = [if (alt) LogicalKeyboardKey.altLeft else mod, if (shift) LogicalKeyboardKey.shiftLeft];
    for (final h in held) {
      await tester.sendKeyDownEvent(h);
    }
    await tester.sendKeyEvent(k);
    for (final h in held.reversed) {
      await tester.sendKeyUpEvent(h);
    }
    await settle(tester);
  }

  testWidgets('save all writes every changed document, asking names for new ones, and stops on cancel', (
    tester,
  ) async {
    final a = File('${root.path}/a.txt')..writeAsStringSync('a');
    final b = File('${root.path}/b.txt')..writeAsStringSync('b');
    await pump(tester);
    final first = (await tester.runAsync(() => ws.open(a.path)))!;
    final untitled = ws.fromClipboard('new');
    final second = (await tester.runAsync(() => ws.open(b.path)))!;
    first.controller.text = 'a2';
    second.controller.text = 'b2';
    await settle(tester);

    // 새 문서의 저장 창에서 그만두면 거기서 멈추고 그 탭이 보인다.
    answers = [null];
    host(tester).saveAll();
    await until(tester, () => answers.isEmpty && identical(ws.active, untitled));
    expect(a.readAsStringSync(), 'a2');
    expect(b.readAsStringSync(), 'b');
    expect(ws.active, same(untitled));

    answers = ['new.txt'];
    ws.activateDocument(first);
    await settle(tester);
    host(tester).saveAll();
    await until(tester, () => ws.documents.every((d) => !d.dirty) && identical(ws.active, first));
    expect(File('${root.path}/new.txt').readAsStringSync(), 'new');
    expect(b.readAsStringSync(), 'b2');
    expect(ws.documents.where((d) => d.dirty), isEmpty);
    expect(ws.active, same(first), reason: '저장 전에 보던 탭으로 돌아온다');
    expect(answers, isEmpty);
  });

  testWidgets('close others closes the tabs of that pane only and asks about changed ones', (tester) async {
    await pump(tester);
    final other = ws.fromClipboard('other pane');
    final keep = ws.fromClipboard('keep');
    ws.moveToOtherPane(other);
    ws.focusPane(0);
    final dirty = ws.fromClipboard('dirty');
    ws.newFile();
    await settle(tester);
    expect(ws.documentsIn(0), contains(keep));
    expect(dirty.dirty, isTrue);

    await tester.tapAt(
      tester.getCenter(find.descendant(of: key('tabs-0'), matching: find.text('● ${_title(keep)}'))),
      buttons: kSecondaryButton,
    );
    await settle(tester);
    await settle(tester);
    await tester.tap(key('tab-menu-file.closeOtherTabs'));
    await settle(tester);
    // 클립보드에서 온 문서는 고친 문서라 묻는다. 취소하면 남는다.
    expect(find.text('취소'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await settle(tester);
    expect(ws.documentsIn(0), contains(dirty));

    host(tester).closeOthers(keep);
    await settle(tester);
    await tester.tap(find.text('저장 안 함'));
    await settle(tester);
    expect(ws.documentsIn(0), [keep]);
    expect(ws.documentsIn(1), [other]);
    expect(ws.active, same(keep));
  });

  testWidgets('the comment keys work in the editor with the language of the document', (tester) async {
    final doc = ws.newFile()..chooseLanguage(FileLanguage.byId('dart')!);
    doc.controller.text = 'void main() {\n  run();\n}';
    await pump(tester);
    await settle(tester);
    await tester.tap(find.byType(CodeEditor));
    await settle(tester);
    doc.controller.selection = const CodeLineSelection.collapsed(index: 1, offset: 2);

    await press(tester, LogicalKeyboardKey.slash);
    expect(doc.controller.text, 'void main() {\n  // run();\n}');
    await press(tester, LogicalKeyboardKey.slash);
    expect(doc.controller.text, 'void main() {\n  run();\n}');

    await press(tester, LogicalKeyboardKey.slash, shift: true);
    expect(doc.controller.text, 'void main() {\n  /* run(); */\n}');
    doc.controller.undo();
    expect(doc.controller.text, 'void main() {\n  run();\n}');

    // 주석이 없는 언어에서는 아무것도 바뀌지 않는다.
    doc.chooseLanguage(FileLanguage.byId('json')!);
    await settle(tester);
    await press(tester, LogicalKeyboardKey.slash);
    expect(doc.controller.text, 'void main() {\n  run();\n}');
  });

  testWidgets('Alt+Z wraps long lines, remembers it, and the overlays paint on wrapped lines', (tester) async {
    settings.setShowWhitespace(true);
    settings.setShowLineEnds(true);
    final doc = ws.newFile()..chooseLanguage(FileLanguage.byId('dart')!);
    doc.controller.text = 'void main() {\n    print(${List.filled(60, 'word').join(' ')});\n}';
    await pump(tester);
    await settle(tester);
    CodeEditor editor() => tester.widget<CodeEditor>(find.byType(CodeEditor));
    double secondLineRows() {
      final p = doc.indicator!.value!.paragraphs.firstWhere((p) => p.index == 1);
      return p.height / p.preferredLineHeight;
    }

    expect(editor().wordWrap, isFalse);
    expect(secondLineRows(), closeTo(1, 0.1));

    await tester.tap(find.byType(CodeEditor));
    await settle(tester);
    await press(tester, LogicalKeyboardKey.keyZ, alt: true);
    await settle(tester);
    expect(settings.wordWrap, isTrue);
    expect(editor().wordWrap, isTrue);
    expect(secondLineRows(), greaterThan(1.5));
    // 접힌 줄 위의 괄호 상자.
    doc.controller.selection = CodeLineSelection.collapsed(index: 1, offset: doc.controller.codeLines[1].length - 1);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect((await EditorSettings.load()).wordWrap, isTrue);

    await press(tester, LogicalKeyboardKey.keyZ, alt: true);
    expect(editor().wordWrap, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a document with a very long line is never wrapped', (tester) async {
    settings.setWordWrap(true);
    final file = File('${root.path}/long.txt')..writeAsStringSync('x' * 30000);
    await pump(tester);
    final doc = (await tester.runAsync(() => ws.open(file.path)))!;
    await settle(tester);
    expect(doc.longLines, isTrue);
    expect(tester.widget<CodeEditor>(find.byType(CodeEditor)).wordWrap, isFalse);
  });

  testWidgets('the tab menu lists save all and close others', (tester) async {
    ws.newFile();
    await pump(tester);
    await settle(tester);
    await tester.tapAt(
      tester.getCenter(find.descendant(of: key('tabs-0'), matching: find.byType(InkWell)).first),
      buttons: kSecondaryButton,
    );
    await settle(tester);
    expect(key('tab-menu-file.saveAll'), findsOneWidget);
    final others = tester.widget<PopupMenuItem<String>>(key('tab-menu-file.closeOtherTabs'));
    expect(others.enabled, isFalse, reason: '탭이 하나뿐');
  });
}

String _title(dynamic doc) => '새 문서 ${doc.untitledNumber}';
