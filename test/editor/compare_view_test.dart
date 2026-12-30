import 'dart:io';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/compare_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

/// 탭의 제목. 같은 이름이 앱 바에도 보이므로(title-bar.md §3) 그것은 뺀다.
Finder tabTitle(String title) => find.byWidgetPredicate(
  (w) => w is Text && w.data == title && w.key != const ValueKey('app-bar-file'),
);

void main() {
  late Directory root;
  late Workspace ws;
  late EditorMenuHub hub;
  String? picked;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_cmp_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    hub = EditorMenuHub();
    picked = null;
  });
  tearDown(() async {
    ws.dispose();
    hub.dispose();
    await deleteTempDir(root);
  });

  String path(String name) => '${root.path}/$name';

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, menuHub: hub, pickOpen: () async => picked),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> open(WidgetTester tester, String name, String text) async {
    File(path(name)).writeAsStringSync(text);
    await tester.runAsync(() => ws.open(path(name)));
    await settle(tester);
  }

  /// 비교 창에서 고르고, 진짜 파일 읽기를 기다린다.
  Future<void> compareWith(WidgetTester tester, Finder choice) async {
    hub.value!.commands[CommandIds.compare].run();
    await settle(tester);
    expect(find.byKey(const ValueKey('dialog-footer-divider')), findsOneWidget);
    await tester.tap(choice);
    for (var i = 0; i < 50 && find.byType(CompareView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await settle(tester);
  }

  String summary(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('compare-summary'))).data!;

  testWidgets('two open tabs: a compare tab with aligned lines, counts and next/previous', (tester) async {
    await pump(tester);
    await open(tester, 'a.txt', 'one\ntwo\nthree\nfour\n');
    await open(tester, 'b.txt', 'one\nTWO\nthree\nfour\nfive\n');
    final a = ws.documents.first;
    ws.activateDocument(a);
    await settle(tester);
    await compareWith(tester, find.byKey(ValueKey('compare-tab-${ws.documents.last.id}')));
    expect(ws.active!.compare, isNotNull);
    expect(ws.active!.viewOnly, isTrue);
    expect(tabTitle('a.txt ↔ b.txt'), findsOneWidget, reason: 'the tab title');
    expect(summary(tester), '차이 2곳 · 지운 줄 1 · 넣은 줄 2');
    expect(find.text('two'), findsOneWidget);
    expect(find.text('five'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('compare-next')));
    await tester.pump();
    expect(find.text('1/2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.f7);
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.f7);
    await tester.pump();
    expect(find.text('1/2'), findsOneWidget, reason: 'wraps round');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('compare with the saved file shows unsaved edits; compare again picks up new edits', (tester) async {
    await pump(tester);
    await open(tester, 'a.txt', 'same\nold\n');
    final doc = ws.active!;
    doc.controller.text = 'same\nnew\n';
    await settle(tester);
    await compareWith(tester, find.byKey(const ValueKey('compare-saved')));
    expect(tabTitle('a.txt ↔ a.txt (저장된 것)'), findsOneWidget);
    expect(summary(tester), '차이 1곳 · 지운 줄 1 · 넣은 줄 1');

    doc.controller.text = 'same\nold\n';
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('compare-refresh')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    expect(summary(tester), '두 쪽이 같습니다.');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a file from disk; ignore whitespace; swap sides', (tester) async {
    await pump(tester);
    await open(tester, 'a.txt', 'if x:\n    go()\n');
    File(path('b.txt')).writeAsStringSync('if x:\n  go()\nextra\n');
    picked = path('b.txt');
    await compareWith(tester, find.byKey(const ValueKey('compare-file')));
    expect(summary(tester), '차이 1곳 · 지운 줄 1 · 넣은 줄 2');
    await tester.tap(find.byKey(const ValueKey('compare-whitespace')));
    await settle(tester);
    expect(summary(tester), '차이 1곳 · 지운 줄 0 · 넣은 줄 1');
    await tester.tap(find.byKey(const ValueKey('compare-swap')));
    await settle(tester);
    expect(tabTitle('b.txt ↔ a.txt'), findsOneWidget);
    expect(summary(tester), '차이 1곳 · 지운 줄 1 · 넣은 줄 0');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a compare tab is not saved in the session and opening a file does not replace it', (tester) async {
    await pump(tester);
    await open(tester, 'a.txt', 'x\n');
    await open(tester, 'b.txt', 'y\n');
    ws.activateDocument(ws.documents.first);
    await compareWith(tester, find.byKey(ValueKey('compare-tab-${ws.documents.last.id}')));
    ws.close(ws.documents.firstWhere((d) => d.fileName == 'a.txt'));
    ws.close(ws.documents.firstWhere((d) => d.fileName == 'b.txt'));
    await settle(tester);
    expect(ws.documents.single.compare, isNotNull);
    await open(tester, 'c.txt', 'z');
    expect(ws.documents, hasLength(2), reason: 'the compare tab is not an empty untitled tab');

    final keeper = SessionKeeper(
      workspace: ws,
      sessions: SessionStore(File(path('session.json'))),
      backups: BackupStore(Directory(path('backups'))),
    );
    expect(keeper.currentSession().tabs.map((t) => t.path), [path('c.txt')]);
    keeper.dispose();
    await tester.pump(const Duration(milliseconds: 600));
  });
}
