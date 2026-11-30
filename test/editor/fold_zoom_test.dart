import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/folding.dart';
import 'package:daylight_notebook/editor/go_to_line.dart';
import 'package:daylight_notebook/editor/status_bar.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  group('indent folding', () {
    List<CodeChunk> run(String text) =>
        const IndentChunkAnalyzer().run(CodeLineEditingController.fromText(text).codeLines);

    test('python blocks, with blank lines inside but not at the end', () {
      const py = 'def a():\n    x = 1\n\n    if x:\n        y()\n\ndef b():\n    pass\n';
      expect(run(py), const [CodeChunk(0, 5), CodeChunk(3, 5), CodeChunk(6, 8)]);
    });

    test('tabs count as indentation; flat text has nothing to fold', () {
      expect(run('a\n\tb\n\tc\nd'), const [CodeChunk(0, 3)]);
      expect(run('one\ntwo\nthree'), isEmpty);
    });

    test('analyzer per language, off for large files', () {
      expect(chunkAnalyzerFor(FileLanguage.of('x.py'), enabled: true), isA<IndentChunkAnalyzer>());
      expect(chunkAnalyzerFor(FileLanguage.of('x.dart'), enabled: true), isA<DefaultCodeChunkAnalyzer>());
      expect(chunkAnalyzerFor(FileLanguage.plain, enabled: true), isA<IndentChunkAnalyzer>());
      expect(chunkAnalyzerFor(FileLanguage.of('x.dart'), enabled: false), isA<NonCodeChunkAnalyzer>());
    });
  });

  group('real line numbers with folds', () {
    CodeLineEditingController folded() {
      // 0 a{  1 b  2 c  3 }  4 d  — 1..2 를 접으면 보이는 줄은 a{, }, d
      final c = CodeLineEditingController.fromText('a{\nb\nc\n}\nd');
      c.collapseChunk(0, 3);
      return c;
    }

    test('visible index maps to the real line', () {
      final c = folded();
      expect(c.codeLines.length, 3);
      expect(realLineOf(c.codeLines, 0), 0);
      expect(realLineOf(c.codeLines, 1), 3);
      expect(realLineOf(c.codeLines, 2), 4);
    });

    test('folded lines and the line shown for a real line, without unfolding', () {
      final c = folded();
      expect(foldedLines(c.codeLines), [0]);
      expect(
        [
          for (final r in [0, 1, 2, 3, 4]) displayIndexOf(c.codeLines, r),
        ],
        [0, 0, 0, 1, 2],
      );
      expect(c.codeLines.length, 3, reason: 'still folded');
      final open = CodeLineEditingController.fromText('a\nb');
      expect(foldedLines(open.codeLines), isEmpty);
      expect(displayIndexOf(open.codeLines, 9), 1);
    });

    test('going to a hidden line unfolds it; going past a fold does not', () {
      final c = folded();
      moveCursorTo(c, 4, 0);
      expect((c.codeLines.length, c.selection.extentIndex), (3, 2));
      final chunks = CodeChunkController(c, const DefaultCodeChunkAnalyzer());
      moveCursorTo(c, 2, 1, chunks: chunks);
      expect(c.codeLines.length, 5);
      expect((c.selection.extentIndex, c.selection.extentOffset), (2, 1));
      chunks.dispose();
    });

    test('selection size counts folded lines', () {
      final c = folded();
      c.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 2, extentOffset: 1);
      // a{ b c } d 의 앞 "a{\nb\nc\n}\nd" 전체 = 2+1+1+1+1+1+1+1+1 = 10
      expect(selectionSize(c), (5, 10));
    });
  });

  group('zoom settings', () {
    test('steps, limits and persistence', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await EditorSettings.load();
      expect(s.zoom, 1);
      s.zoomIn();
      s.zoomIn();
      expect(s.zoomPercent, 120);
      for (var i = 0; i < 50; i++) {
        s.zoomOut();
      }
      expect(s.zoom, EditorSettings.minZoom);
      s.setValue(9);
      expect(s.zoom, EditorSettings.maxZoom);
      s.resetZoom();
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble(EditorSettings.zoomKey), 1);
      expect((await EditorSettings.load()).zoom, 1);
    });
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    late EditorSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await EditorSettings.load();
      root = Directory.systemTemp.createTempSync('dn_fold_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      EditorSettingsScope(
        settings: settings,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}),
        ),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {bool alt = false, bool shift = false}) async {
      final mod = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      final modifiers = [if (alt) LogicalKeyboardKey.altLeft else mod, if (shift) LogicalKeyboardKey.shiftLeft];
      for (final m in modifiers) {
        await tester.sendKeyDownEvent(m);
      }
      await tester.sendKeyEvent(key);
      for (final m in modifiers.reversed) {
        await tester.sendKeyUpEvent(m);
      }
      await settle(tester);
    }

    testWidgets('zoom shortcuts change the editor font and the toolbar shows it', (tester) async {
      ws.fromClipboard('hello');
      await pump(tester);
      await settle(tester);
      double fontSize() => tester.widget<CodeEditor>(find.byType(CodeEditor)).style!.fontSize!;
      final base = fontSize();
      final zoomButton = find.byKey(const ValueKey('toolbar-zoom'));
      expect(find.text('100%'), findsOneWidget);
      expect(tester.widget<TextButton>(zoomButton).onPressed, isNull);

      await press(tester, LogicalKeyboardKey.equal);
      await press(tester, LogicalKeyboardKey.equal);
      expect(settings.zoomPercent, 120);
      expect(fontSize(), closeTo(base * 1.2, 0.01));
      expect(find.text('120%'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.minus);
      expect(find.text('110%'), findsOneWidget);

      await tester.tap(zoomButton);
      await settle(tester);
      expect(settings.zoom, 1);
      expect(find.text('100%'), findsOneWidget);
    });

    testWidgets('fold all and unfold all; the status bar keeps real line numbers', (tester) async {
      final doc = ws.fromClipboard('void a() {\n  one();\n  two();\n}\n\nvoid b() {\n  three();\n}\n');
      doc.chooseLanguage(FileLanguage.byId('dart')!);
      await pump(tester);
      await settle(tester);
      // 접기 분석은 isolate 에서 돈다.
      for (var i = 0; i < 100 && (doc.chunks?.value.isEmpty ?? true); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(doc.chunks!.value, isNotEmpty);

      final wasDirty = doc.dirty;
      await press(tester, LogicalKeyboardKey.digit0, alt: true);
      expect(doc.controller.codeLines.length, 6, reason: 'two bodies folded: 9 lines -> 6');
      expect(doc.dirty, wasDirty, reason: 'folding is not an edit');
      expect(doc.controller.text, contains('two();'), reason: 'folding never changes the text');

      doc.controller.selection = const CodeLineSelection.collapsed(index: 3, offset: 0); // 보이는 4번째 = 실제 6번째 줄
      await settle(tester);
      expect(find.text('줄 6, 열 1'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.digit0, alt: true, shift: true);
      expect(doc.controller.codeLines.length, 9);
    });
  });

  test('folding and unfolding a saved file keeps it unmodified; editing still marks it', () async {
    final root = Directory.systemTemp.createTempSync('dn_fold_dirty_');
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    File('${root.path}/a.dart').writeAsStringSync('void a() {\n  one();\n}\n');
    final doc = await ws.open('${root.path}/a.dart');
    var edits = 0;
    doc.edits.addListener(() => edits++);
    doc.controller.collapseChunk(0, 2);
    expect(doc.controller.codeLines.length, 3);
    expect(doc.dirty, isFalse);
    doc.controller.expandChunk(0);
    expect(doc.dirty, isFalse);
    expect(edits, 0, reason: 'no backup for a fold');
    doc.controller.text = 'void a() {}\n';
    expect(doc.dirty, isTrue);
    ws.dispose();
    await deleteTempDir(root);
  });

  test('text built in slices matches the controller text, folded or not', () async {
    final text = List.generate(5000, (i) => i % 10 == 0 ? 'f$i() {' : (i % 10 == 9 ? '}' : '  line $i')).join('\n');
    final c = CodeLineEditingController.fromText('$text\n');
    expect(await EditorDocument.textInSlices(c.codeLines, sliceLines: 333), c.text);
    c.collapseChunk(0, 9);
    c.collapseChunk(20, 29);
    expect(await EditorDocument.textInSlices(c.codeLines, sliceLines: 333), '$text\n');
    expect(await EditorDocument.textInSlices(CodeLineEditingController.fromText('').codeLines), '');
  });
}
