import 'dart:io';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;

  Workspace make() => Workspace(
    copies: SaveCopies(Directory('${root.path}/copies')),
    recent: RecentFiles(File('${root.path}/recent.json')),
    windows: false,
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_split_');
    ws = make();
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  group('model', () {
    test('one tab cannot be moved; with two, moving splits side by side and focuses the other pane', () {
      final a = ws.newFile();
      expect(ws.canMoveToOtherPane, isFalse);
      ws.moveToOtherPane(a);
      expect(ws.isSplit, isFalse);
      final b = ws.newFile();
      ws.moveToOtherPane(b);
      expect(ws.split, SplitAxis.row);
      expect(ws.documentsIn(0), [a]);
      expect(ws.documentsIn(1), [b]);
      expect((ws.activeIn(0), ws.activeIn(1), ws.active), (a, b, b));
      expect(ws.focusedPane, 1);
    });

    test('new tabs go to the focused pane, after its current tab', () {
      final a = ws.newFile();
      final b = ws.newFile();
      ws.moveToOtherPane(b);
      final c = ws.newFile();
      expect(ws.documentsIn(1), [b, c]);
      ws.focusPane(0);
      expect(ws.active, a);
      final d = ws.newFile();
      expect(ws.documentsIn(0), [a, d]);
      expect(ws.documents, [a, d, b, c]);
    });

    test('activating a tab focuses its pane; the other pane keeps its tab', () {
      final a = ws.newFile();
      final b = ws.newFile();
      ws.moveToOtherPane(b);
      ws.activate(ws.documents.indexOf(a));
      expect((ws.focusedPane, ws.active, ws.activeIn(1)), (0, a, b));
    });

    test('closing the last tab of a pane, or moving it back, closes the split', () {
      final a = ws.newFile();
      final b = ws.newFile();
      ws.moveToOtherPane(b);
      ws.close(b);
      expect(ws.isSplit, isFalse);
      expect((ws.active, ws.focusedPane), (a, 0));

      final c = ws.newFile();
      ws.moveToOtherPane(c);
      ws.moveToOtherPane(c); // 돌아온다
      expect(ws.isSplit, isFalse);
      expect(ws.documentsIn(0), [a, c]);
      expect(ws.active, c);
    });

    test('closing the shown tab shows the previous tab of the same pane', () {
      final a = ws.newFile();
      final b = ws.newFile();
      final c = ws.newFile();
      ws.moveToOtherPane(c);
      final d = ws.newFile(); // 오른쪽: c, d
      ws.focusPane(0);
      ws.activateDocument(b);
      ws.close(b);
      expect((ws.activeIn(0), ws.activeIn(1)), (a, d));
    });

    test('reordering inside a pane leaves the other pane where it is', () {
      final a = ws.newFile();
      final b = ws.newFile();
      final c = ws.newFile();
      ws.moveToOtherPane(b); // 왼쪽 a c, 오른쪽 b
      expect(ws.documents, [a, b, c]);
      ws.moveInPane(0, 0, 1);
      expect(ws.documentsIn(0), [c, a]);
      expect(ws.documents, [c, b, a]);
      expect(ws.documentsIn(1), [b]);
    });

    test('unsplit keeps every tab and the one being looked at; direction and ratio are bounded', () {
      final a = ws.newFile();
      final b = ws.newFile();
      ws.moveToOtherPane(b);
      ws.setSplitAxis(SplitAxis.column);
      expect(ws.split, SplitAxis.column);
      ws.setSplitRatio(0.01);
      expect(ws.splitRatio, Workspace.minSplitRatio);
      ws.unsplit();
      expect(ws.isSplit, isFalse);
      expect(ws.documentsIn(0), [a, b]);
      expect(ws.active, b);
    });
  });

  test('the split, each pane\'s tabs and what each pane showed come back in the next session', () async {
    File('${root.path}/a.txt').writeAsStringSync('A');
    File('${root.path}/b.txt').writeAsStringSync('B');
    File('${root.path}/c.txt').writeAsStringSync('C');
    SessionKeeper keeperFor(Workspace w) => SessionKeeper(
      workspace: w,
      sessions: SessionStore(File('${root.path}/session.json')),
      backups: BackupStore(Directory('${root.path}/backups')),
      backupDelay: const Duration(milliseconds: 10),
      sessionDelay: const Duration(milliseconds: 10),
    );
    final first = keeperFor(ws);
    await first.restore();
    final a = await ws.open('${root.path}/a.txt');
    final b = await ws.open('${root.path}/b.txt');
    await ws.open('${root.path}/c.txt');
    ws.moveToOtherPane(b);
    ws.setSplitAxis(SplitAxis.column);
    ws.setSplitRatio(0.3);
    ws.activateDocument(a); // 포커스는 위쪽, a
    await first.flush();
    first.dispose();

    final next = make();
    final keeper = keeperFor(next);
    await keeper.restore();
    expect(next.split, SplitAxis.column);
    expect(next.splitRatio, closeTo(0.3, 1e-9));
    expect([for (final d in next.documentsIn(0)) d.fileName], ['a.txt', 'c.txt']);
    expect([for (final d in next.documentsIn(1)) d.fileName], ['b.txt']);
    expect((next.active?.fileName, next.focusedPane, next.activeIn(1)?.fileName), ('a.txt', 0, 'b.txt'));
    keeper.dispose();
    next.dispose();
  });

  group('screen', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 100));

    Future<void> keys(WidgetTester tester, LogicalKeyboardKey key, {bool meta = false}) async {
      if (meta) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      if (meta) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await settle(tester);
    }

    testWidgets('⌘\\ shows two editors side by side; F8 goes back and forth; moving the last tab back joins them', (
      tester,
    ) async {
      ws.fromClipboard('left');
      ws.fromClipboard('right');
      await pump(tester);
      await settle(tester);
      expect(find.byType(CodeEditor), findsOneWidget);

      await keys(tester, LogicalKeyboardKey.backslash, meta: true);
      expect(ws.isSplit, isTrue);
      expect(find.byType(CodeEditor), findsNWidgets(2));
      expect(find.byKey(const ValueKey('tabs-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('tabs-1')), findsOneWidget);
      expect(tester.takeException(), isNull);
      final left = tester.getRect(find.byKey(const ValueKey('pane-0')));
      final right = tester.getRect(find.byKey(const ValueKey('pane-1')));
      expect(right.left, greaterThanOrEqualTo(left.right));
      expect(ws.activeIn(1)!.focusNode.hasFocus, isTrue);

      await keys(tester, LogicalKeyboardKey.f8);
      expect(ws.focusedPane, 0);
      expect(ws.active!.controller.text, 'left');
      expect(ws.active!.focusNode.hasFocus, isTrue);

      // 편집기를 누르면 그 영역이 지금 영역이 된다.
      await tester.tap(find.byType(CodeEditor).last);
      await settle(tester);
      expect(ws.focusedPane, 1);

      // 오른쪽의 하나뿐인 탭을 왼쪽으로 옮기면 분할이 풀린다 (편집기는 새로 만들지 않고 옮겨 간다).
      final editorState = tester.state(find.byType(CodeEditor).last);
      await keys(tester, LogicalKeyboardKey.backslash, meta: true);
      expect(ws.isSplit, isFalse);
      expect(find.byType(CodeEditor), findsOneWidget);
      expect(ws.active!.controller.text, 'right');
      expect(tester.state(find.byType(CodeEditor)), same(editorState));
      expect(ws.active!.focusNode.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 600));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('top and bottom; the handle between the panes resizes them', (tester) async {
      ws.newFile();
      ws.moveToOtherPane(ws.newFile());
      ws.setSplitAxis(SplitAxis.column);
      await pump(tester);
      await settle(tester);
      final top = tester.getRect(find.byKey(const ValueKey('pane-0')));
      final bottom = tester.getRect(find.byKey(const ValueKey('pane-1')));
      expect(bottom.top, greaterThanOrEqualTo(top.bottom));
      await tester.drag(find.byKey(const ValueKey('split-handle')), const Offset(0, 60));
      await settle(tester);
      expect(ws.splitRatio, greaterThan(0.5));
      expect(tester.getRect(find.byKey(const ValueKey('pane-0'))).height, greaterThan(top.height));
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('each pane\'s tab strip lists only its own tabs', (tester) async {
      ws.fromClipboard('one');
      ws.fromClipboard('two');
      ws.moveToOtherPane(ws.fromClipboard('three'));
      await pump(tester);
      await settle(tester);
      final leftTabs = find.descendant(of: find.byKey(const ValueKey('tabs-0')), matching: find.textContaining('새 문서'));
      final rightTabs = find.descendant(
        of: find.byKey(const ValueKey('tabs-1')),
        matching: find.textContaining('새 문서'),
      );
      expect(leftTabs, findsNWidgets(2));
      expect(rightTabs, findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('tabs-1')), matching: find.text('● 새 문서 3')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 600));
    });
  });
}
