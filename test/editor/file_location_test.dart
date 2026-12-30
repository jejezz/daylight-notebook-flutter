import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/shell_actions.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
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
  late List<List<LaunchSpec>> launched;
  var launchOk = true;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_loc_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    launched = [];
    launchOk = true;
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
      home: WorkspaceScreen(
        workspace: ws,
        onAbout: () {},
        launch: (c) async {
          launched.add(c);
          return launchOk;
        },
      ),
    ),
  );
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> openFile(WidgetTester tester, String name) async {
    final f = File('${root.path}/$name')..writeAsStringSync('x');
    await tester.runAsync(() => ws.open(f.path));
  }

  Future<void> rightClickTab(WidgetTester tester, String title) async {
    await tester.tap(tabTitle(title), buttons: kSecondaryButton);
    // 메뉴는 첫 프레임에 크기를 재고 다음 프레임에 제자리에 놓인다.
    await settle(tester);
    await settle(tester);
  }

  testWidgets('the tab menu copies the path, reveals the file and opens a terminal in its folder', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    await openFile(tester, 'a.txt');
    await pump(tester);
    await settle(tester);
    final path = ws.active!.path!;

    await rightClickTab(tester, 'a.txt');
    expect(find.text('경로 복사'), findsOneWidget);
    await tester.tap(find.text('경로 복사'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(clipboard, path);
    expect(find.text('경로를 복사했습니다.'), findsOneWidget);

    await rightClickTab(tester, 'a.txt');
    await tester.tap(find.text('파일 위치 열기'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(launched.single.first.arguments, contains(contains('a.txt')));

    await rightClickTab(tester, 'a.txt');
    await tester.tap(find.text('여기서 터미널 열기'));
    await tester.pump(const Duration(milliseconds: 600));
    final terminal = launched.last.first;
    expect([...terminal.arguments, ?terminal.workingDirectory].join(' '), contains(File(path).parent.path));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('right-clicking another tab shows it first; an unsaved document has no path actions', (tester) async {
    await openFile(tester, 'a.txt');
    ws.newFile();
    await pump(tester);
    await settle(tester);
    await rightClickTab(tester, 'a.txt');
    expect(ws.active!.fileName, 'a.txt');
    await tester.tapAt(Offset.zero);
    await settle(tester);

    await rightClickTab(tester, '새 문서 1');
    final copy = tester.widget<PopupMenuItem<String>>(find.byKey(const ValueKey('tab-menu-file.copyPath')));
    expect(copy.enabled, isFalse);
    await tester.tapAt(Offset.zero);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a failed launch is reported', (tester) async {
    launchOk = false;
    await openFile(tester, 'a.txt');
    await pump(tester);
    await settle(tester);
    await rightClickTab(tester, 'a.txt');
    await tester.tap(find.text('파일 위치 열기'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('띄우지 못했습니다'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the shortcut list shows this platform\'s keys, grouped, and filters by name or key', (tester) async {
    ws.newFile();
    await pump(tester);
    await settle(tester);
    // 명령 팔레트와 같은 명령: 등록부에서 찾아 부른다.
    final state = tester.state(find.byType(WorkspaceScreen)) as dynamic;
    state.showShortcuts();
    await settle(tester);
    expect(find.byKey(const ValueKey('dialog-footer-divider')), findsOneWidget);
    expect(find.text('단축키 목록'), findsWidgets);
    expect(find.text('파일'), findsOneWidget);
    expect(find.textContaining('다른 이름으로 저장'), findsOneWidget);
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    expect(find.text(mac ? '⇧⌘S' : 'Ctrl+Shift+S'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('shortcuts-search')), '줄 선택');
    await settle(tester);
    expect(find.textContaining('다른 이름으로 저장'), findsNothing);
    expect(find.text('줄 선택'), findsWidgets);
    expect(find.text('편집기'), findsOneWidget); // 편집기가 직접 받는 키 묶음
    await tester.enterText(find.byKey(const ValueKey('shortcuts-search')), 'zzzz');
    await settle(tester);
    expect(find.text('맞는 단축키가 없습니다.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
