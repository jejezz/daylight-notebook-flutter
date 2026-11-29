import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/folder_search_panel.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  late Directory project;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_folder_panel_');
    project = Directory('${root.path}/project')..createSync();
    File('${project.path}/main.dart').writeAsStringSync('void main() {\n  print(needle);\n}\n');
    File('${project.path}/lib/util.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('// needle here\nfinal x = 1; // and needle again\n');
    File('${project.path}/notes.md').writeAsStringSync('nothing\n');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() {
    ws.dispose();
    root.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, pickFolder: (_) async => project.path),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> shortcut(WidgetTester tester) async {
    final mod = Platform.isMacOS ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await settle(tester);
  }

  /// 검색은 다른 isolate 에서 돈다: 실제 시간을 흘려보내며 끝날 때까지.
  Future<void> waitForSearch(WidgetTester tester) async {
    final controller = tester.widget<FolderSearchPanel>(find.byType(FolderSearchPanel)).controller;
    for (var i = 0; i < 100 && controller.done == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(controller.done, isNotNull);
    await settle(tester);
  }

  testWidgets('the shortcut opens the panel with the document folder; results open the file at the match', (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(() => ws.open('${project.path}/notes.md'));
    await settle(tester);

    await shortcut(tester);
    expect(find.byType(FolderSearchPanel), findsOneWidget);
    final folderField = tester.widget<TextField>(find.byKey(const ValueKey('folder-search-folder')));
    expect(folderField.controller!.text, project.path);

    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), 'needle');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitForSearch(tester);

    expect(find.textContaining('일치 3개'), findsOneWidget);
    expect(find.textContaining('util.dart'), findsOneWidget);
    expect(find.textContaining('main.dart'), findsOneWidget);
    // lib/util.dart 가 main.dart 보다 먼저 (이름순 깊이 우선): 그 둘째 일치 줄을 누른다.
    await tester.tap(find.textContaining('final x = 1'));
    // 파일 읽기는 실제 입출력이다.
    for (var i = 0; i < 30 && ws.active?.path != '${project.path}/lib/util.dart'; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await settle(tester);

    final doc = ws.active!;
    expect(doc.path, '${project.path}/lib/util.dart');
    expect(doc.controller.selectedText, 'needle');
    expect(doc.controller.selection.extentIndex, 1);

    // Esc 로 닫아도 결과는 남는다.
    await tester.tap(find.byKey(const ValueKey('folder-search-close')));
    await settle(tester);
    expect(find.byType(FolderSearchPanel), findsNothing);
    // 앱 바 단추로 다시 연다.
    await tester.tap(find.byKey(const ValueKey('folder-search-button')));
    await settle(tester);
    expect(find.textContaining('final x = 1'), findsOneWidget);
  });

  testWidgets('works from the start screen with a picked folder; no matches says so', (tester) async {
    await pump(tester);
    await shortcut(tester);
    expect(find.text('찾을 폴더를 고르세요'), findsOneWidget);
    await tester.tap(find.byTooltip('폴더 고르기'));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), 'absent-word');
    await tester.tap(find.byKey(const ValueKey('folder-search-start')));
    await waitForSearch(tester);
    expect(find.text('결과 없음'), findsOneWidget);
  });

  testWidgets('a broken regex shows its error and cannot be started', (tester) async {
    await pump(tester);
    await shortcut(tester);
    await tester.tap(find.byTooltip('정규식'));
    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), '(');
    await settle(tester);
    final start = tester.widget<IconButton>(find.byKey(const ValueKey('folder-search-start')));
    expect(start.onPressed, isNull);
  });
}
