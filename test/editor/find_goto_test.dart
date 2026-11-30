import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/find_panel.dart';
import 'package:daylight_notebook/editor/go_to_line.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  group('parseGoTo', () {
    test('line, line:column and invalid input', () {
      expect(parseGoTo('12', 100), (line: 11, column: 0));
      expect(parseGoTo(' 3:7 ', 100), (line: 2, column: 6));
      expect(parseGoTo('3,7', 100), (line: 2, column: 6));
      expect(parseGoTo('3:0', 100), (line: 2, column: 0));
      expect(parseGoTo('0', 100), isNull);
      expect(parseGoTo('101', 100), isNull);
      expect(parseGoTo('', 100), isNull);
      expect(parseGoTo('abc', 100), isNull);
    });

    test('column past the end of the line is clamped', () {
      final c = CodeLineEditingController.fromText('ab\ncdef');
      moveCursorTo(c, 1, 99);
      expect((c.selection.extentIndex, c.selection.extentOffset), (1, 4));
      moveCursorTo(c, 9, 0);
      expect(c.selection.extentIndex, 1);
    });
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    setUp(() {
      root = Directory.systemTemp.createTempSync('dn_find_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    /// 찾기는 isolate 에서 돈다. 결과가 올 때까지 실제 시간으로 기다린다.
    Future<void> untilFound(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(done(), isTrue, reason: 'search did not finish');
    }

    testWidgets('find counts matches, moves between them and honours match case', (tester) async {
      final doc = ws.fromClipboard('apple Apple\nAPPLE pie\napple');
      await pump(tester);
      await settle(tester);

      // 닫힌 찾기 줄은 자리를 차지하지 않는다.
      final top = tester.getTopLeft(find.byType(CodeEditor)).dy;
      expect(tester.getSize(find.byType(FindPanel)).height, 0);
      doc.find.findMode();
      await settle(tester);
      expect(find.text('찾기'), findsOneWidget); // 찾기 칸
      expect(tester.getSize(find.byType(FindPanel)).height, greaterThan(0));
      expect(tester.getTopLeft(find.byType(CodeEditor)).dy, top);
      await tester.enterText(find.byType(TextField).first, 'apple');
      await untilFound(tester, () => (doc.find.value?.result?.matches.length ?? 0) == 4);
      expect(find.textContaining('/4'), findsOneWidget);

      final first = doc.find.currentMatchSelection!;
      doc.find.nextMatch();
      await settle(tester);
      expect(doc.find.currentMatchSelection, isNot(first));

      doc.find.toggleCaseSensitive();
      await untilFound(tester, () => doc.find.value?.result?.matches.length == 2);
      expect(find.textContaining('/2'), findsOneWidget);
    });

    testWidgets('no match is shown, replace all changes the text and marks it modified', (tester) async {
      File('${root.path}/r.txt').writeAsStringSync('foo bar foo\nfoo\n');
      late final EditorDocument doc;
      await tester.runAsync(() async => doc = await ws.open('${root.path}/r.txt'));
      await pump(tester);
      await settle(tester);
      expect(doc.dirty, isFalse);

      doc.find.replaceMode();
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await untilFound(tester, () => doc.find.value?.searching == false);
      await settle(tester);
      expect(find.text('결과 없음'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'foo');
      await untilFound(tester, () => doc.find.value?.result?.matches.length == 3);
      await tester.enterText(find.byType(TextField).at(1), 'qux');
      await settle(tester);
      await tester.tap(find.text('모두 바꾸기'));
      await settle(tester);
      expect(doc.controller.text, 'qux bar qux\nqux\n');
      expect(doc.dirty, isTrue);
    });

    testWidgets('Ctrl+G moves the cursor to the typed line', (tester) async {
      final doc = ws.fromClipboard([for (var i = 1; i <= 50; i++) 'line $i'].join('\n'));
      await pump(tester);
      await settle(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(find.text('줄로 이동'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('go-to-line-field')), '30:3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('줄로 이동'), findsNothing);
      expect((doc.controller.selection.extentIndex, doc.controller.selection.extentOffset), (29, 2));
      expect(find.text('줄 30, 열 3'), findsOneWidget);
    });

    testWidgets('an out-of-range line shows an error and keeps the dialog open', (tester) async {
      ws.fromClipboard('a\nb');
      await pump(tester);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('status-position')));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('go-to-line-field')), '9');
      await tester.tap(find.text('이동'));
      await settle(tester);
      expect(find.text('1부터 2 사이의 줄 번호를 적으세요'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await settle(tester);
      await settle(tester); // 닫히는 애니메이션
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
