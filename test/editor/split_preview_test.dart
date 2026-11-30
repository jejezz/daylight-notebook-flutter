import 'dart:io';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/markdown_view.dart';
import 'package:daylight_notebook/viewers/viewer.dart';
import 'package:daylight_notebook/viewers/viewer_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_split_md_');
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

  Future<void> openFile(WidgetTester tester, String name, String text) async {
    final f = File('${root.path}/$name')..writeAsStringSync(text);
    await tester.runAsync(() => ws.open(f.path));
    await settle(tester);
  }

  test('the registry: Markdown has a viewer, plain text does not', () {
    final md = ws.fromClipboard('# a')..chooseLanguage(FileLanguage.byId('markdown')!);
    final txt = ws.fromClipboard('a');
    expect(viewerFor(md), isA<MarkdownViewer>());
    expect(viewerFor(txt), isNull);
    txt.setViewMode(ViewMode.split);
    expect(txt.viewMode, ViewMode.edit, reason: 'no viewer, so always editing');
  });

  testWidgets('side by side: editor and preview together; the same editor is kept when switching', (tester) async {
    await pump(tester);
    await openFile(tester, 'a.md', '# 처음\n');
    final editorState = tester.state(find.byType(CodeEditor));
    await tester.tap(find.byKey(const ValueKey('split-preview-toggle')));
    await settle(tester);
    expect(ws.active!.viewMode, ViewMode.split);
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(find.byType(MarkdownView), findsOneWidget);
    expect(tester.state(find.byType(CodeEditor)), same(editorState));
    final editorRect = tester.getRect(find.byType(CodeEditor));
    final previewRect = tester.getRect(find.byType(MarkdownView));
    expect(previewRect.left, greaterThanOrEqualTo(editorRect.right - 1));

    // 보기만으로, 다시 편집으로: 편집기는 같은 것.
    await tester.tap(find.byKey(const ValueKey('preview-toggle')));
    await settle(tester);
    expect(ws.active!.viewMode, ViewMode.view);
    await tester.tap(find.byKey(const ValueKey('preview-toggle')));
    await settle(tester);
    expect(ws.active!.viewMode, ViewMode.edit);
    expect(tester.state(find.byType(CodeEditor)), same(editorState));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('side by side: the preview follows typing once it pauses', (tester) async {
    await pump(tester);
    await openFile(tester, 'a.md', '# 처음\n');
    ws.active!.setViewMode(ViewMode.split);
    await settle(tester);
    expect(find.text('처음'), findsOneWidget);
    ws.active!.controller.text = '# 바꿈\n';
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('바꿈'), findsNothing, reason: 'waits for typing to pause');
    await tester.pump(ViewerPane.debounce);
    await tester.pump();
    expect(find.text('바꿈'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('side by side: scrolling either side moves the other by the same fraction', (tester) async {
    await pump(tester);
    final text = [for (var i = 0; i < 300; i++) 'line $i\n'].join('\n');
    await openFile(tester, 'long.md', text);
    final doc = ws.active!..setViewMode(ViewMode.split);
    await settle(tester);
    await settle(tester);
    final editor = doc.scroll.verticalScroller;
    final preview = tester.widget<MarkdownView>(find.byType(MarkdownView)).controller!;
    double fraction(ScrollController c) => c.position.pixels / c.position.maxScrollExtent;

    editor.jumpTo(editor.position.maxScrollExtent / 2);
    await tester.pump();
    expect(fraction(preview), closeTo(0.5, 0.01));

    preview.jumpTo(preview.position.maxScrollExtent * 0.8);
    await tester.pump();
    expect(fraction(editor), closeTo(0.8, 0.01));
    await tester.pump(const Duration(milliseconds: 600));
  });

  test('the view mode is kept in the session', () async {
    File('${root.path}/a.md').writeAsStringSync('# a');
    SessionKeeper keeper(Workspace w) => SessionKeeper(
      workspace: w,
      sessions: SessionStore(File('${root.path}/session.json')),
      backups: BackupStore(Directory('${root.path}/backups')),
      backupDelay: const Duration(milliseconds: 10),
      sessionDelay: const Duration(milliseconds: 10),
    );
    final first = keeper(ws);
    await first.restore();
    (await ws.open('${root.path}/a.md')).setViewMode(ViewMode.split);
    await first.flush();
    first.dispose();
    expect(File('${root.path}/session.json').readAsStringSync(), contains('"view":"split"'));

    final next = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    final k = keeper(next);
    await k.restore();
    expect(next.active!.viewMode, ViewMode.split);
    k.dispose();
    next.dispose();
  });
}
