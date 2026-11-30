import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/explorer/folder_sidebar_state.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

void main() {
  group('FolderSidebarState', () {
    test('opening a folder shows the sidebar; width is clamped; refresh bumps the revision', () {
      final s = FolderSidebarState();
      var notified = 0;
      s.addListener(() => notified++);
      expect(s.visible, isFalse);
      s.open('/tmp/x');
      expect((s.folder, s.visible), ('/tmp/x', true));
      s.setWidth(10);
      expect(s.width, FolderSidebarState.minWidth);
      s.setWidth(10000);
      expect(s.width, FolderSidebarState.maxWidth);
      final r = s.revision;
      s.refresh();
      expect(s.revision, r + 1);
      s.toggle();
      expect(s.visible, isFalse);
      expect(notified, greaterThan(0));
      s.dispose();
    });
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    String? picked;

    setUp(() {
      root = Directory.systemTemp.createTempSync('dn_sidebar_');
      Directory('${root.path}/proj/src').createSync(recursive: true);
      File('${root.path}/proj/readme.md').writeAsStringSync('# hi');
      File('${root.path}/proj/src/main.dart').writeAsStringSync('void main() {}');
      ws = Workspace(
        copies: SaveCopies(Directory('${root.path}/copies')),
        recent: RecentFiles(File('${root.path}/recent.json')),
        windows: false,
      );
      picked = null;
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
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, pickFolder: (_) async => picked),
      ),
    );

    // 트리는 폴더를 비동기로 읽는다: 진짜 IO 를 기다린다.
    Future<void> waitFor(WidgetTester tester, Finder finder) async {
      for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets('the sidebar is hidden until a folder is opened; then it lists the folder', (tester) async {
      await pump(tester);
      expect(find.byKey(const ValueKey('folder-sidebar')), findsNothing);
      ws.sidebar.open('${root.path}/proj');
      await tester.pump();
      expect(find.byKey(const ValueKey('folder-sidebar')), findsOneWidget);
      expect(find.text('proj'), findsWidgets); // 머리줄과 트리의 뿌리 줄
      await waitFor(tester, find.text('readme.md'));
      expect(find.text('readme.md'), findsOneWidget);
      expect(find.text('src'), findsOneWidget);
    });

    testWidgets('double-clicking a file opens it in a tab', (tester) async {
      ws.sidebar.open('${root.path}/proj');
      await pump(tester);
      await waitFor(tester, find.text('readme.md'));
      await tester.tap(find.text('readme.md'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('readme.md'));
      for (var i = 0; i < 50 && ws.documents.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(ws.active?.fileName, 'readme.md');
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('the empty sidebar offers to open a folder, and the close button hides it', (tester) async {
      ws.sidebar.setVisible(true);
      await pump(tester);
      expect(find.text('폴더를 열면 여기에 파일이 보입니다. 폴더를 창에 끌어다 놓아도 됩니다.'), findsOneWidget);
      picked = '${root.path}/proj';
      await tester.tap(find.widgetWithText(OutlinedButton, '폴더 열기…'));
      await tester.pump();
      expect(ws.sidebar.folder, '${root.path}/proj');
      await tester.tap(find.byKey(const ValueKey('sidebar-close')));
      await tester.pump();
      expect(find.byKey(const ValueKey('folder-sidebar')), findsNothing);
      expect(ws.sidebar.folder, '${root.path}/proj', reason: 'hiding keeps the folder');
    });

    testWidgets('dragging the edge resizes the sidebar', (tester) async {
      ws.sidebar.open('${root.path}/proj');
      await pump(tester);
      final before = ws.sidebar.width;
      await tester.drag(find.byKey(const ValueKey('sidebar-resize')), const Offset(60, 0));
      await tester.pump();
      expect(ws.sidebar.width, closeTo(before + 60, 1));
    });

    testWidgets('⌘⇧E shows and hides the sidebar', (tester) async {
      await pump(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(ws.sidebar.visible, isTrue);
      expect(find.byKey(const ValueKey('folder-sidebar')), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });
}
