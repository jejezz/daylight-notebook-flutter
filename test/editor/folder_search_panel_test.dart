import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/file_paths.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/folder_search_panel.dart';
import 'package:daylight_notebook/editor/status_bar.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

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
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, pickFolder: (_) async => project.path),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> shortcut(WidgetTester tester) async {
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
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
    // 칠한 말은 줄의 흐린 색이 아니라 본문색 굵게: 바탕 위에서 읽힌다.
    final painted = <TextStyle>[];
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span.style?.backgroundColor != null) painted.add(span.style!);
        return true;
      });
    }
    final scheme = Theme.of(tester.element(find.byType(FolderSearchPanel))).colorScheme;
    expect(painted, hasLength(3));
    for (final style in painted) {
      expect(style.color, scheme.onSurface);
      expect(style.backgroundColor, scheme.tertiaryContainer);
      expect(style.fontWeight, FontWeight.w700);
    }
    // lib/util.dart 가 main.dart 보다 먼저 (이름순 깊이 우선): 그 둘째 일치 줄을 누른다.
    await tester.tap(find.textContaining('final x = 1'));
    // 파일 읽기는 실제 입출력이다.
    for (var i = 0; i < 30 && ws.active?.path != canonicalPath('${project.path}/lib/util.dart'); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await settle(tester);

    final doc = ws.active!;
    expect(doc.path, canonicalPath('${project.path}/lib/util.dart'));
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

  testWidgets('the title names the scope; the status bar stands apart from the panel', (tester) async {
    await pump(tester);
    ws.fromClipboard('needle');
    await settle(tester);
    await shortcut(tester);
    String title() => tester.widget<Text>(find.byKey(const ValueKey('folder-search-title'))).data!;
    expect(title(), '폴더에서 찾기');
    await tester.tap(find.text('열린 문서'));
    await settle(tester);
    expect(title(), '열린 문서에서 찾기');
    await tester.tap(find.text('폴더'));
    await settle(tester);
    expect(title(), '폴더에서 찾기');

    final panel = tester.widget<Material>(
      find.descendant(of: find.byType(FolderSearchPanel), matching: find.byType(Material)).first,
    );
    final bar = tester.widget<DecoratedBox>(
      find.descendant(of: find.byType(StatusBar), matching: find.byType(DecoratedBox)).first,
    );
    final decoration = bar.decoration as BoxDecoration;
    final scheme = Theme.of(tester.element(find.byType(StatusBar))).colorScheme;
    expect(decoration.color, isNot(panel.color));
    expect((decoration.border as Border).top.color, scheme.outline);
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

  testWidgets('an open file is searched from the editor, unsaved edits included, and not twice', (tester) async {
    await pump(tester);
    final main = await tester.runAsync(() => ws.open('${project.path}/main.dart'));
    main!.controller.text = 'void main() {\n  print(needle);\n  // needle added, not saved\n}\n';
    await settle(tester);
    await shortcut(tester);
    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), 'needle');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitForSearch(tester);
    final controller = tester.widget<FolderSearchPanel>(find.byType(FolderSearchPanel)).controller;
    expect(
      [for (final f in controller.files) (f.relative, f.matches, f.documentId != null)],
      [('main.dart', 2, true), ('lib/util.dart', 2, false)],
    );
  });

  testWidgets('replace all: open files change in the editor (undoable), others on disk; removed files stay', (
    tester,
  ) async {
    File('${project.path}/notes.md').writeAsStringSync('a needle in notes\n');
    await pump(tester);
    final main = await tester.runAsync(() => ws.open('${project.path}/main.dart'));
    await settle(tester);
    await shortcut(tester);
    await tester.tap(find.byKey(const ValueKey('folder-search-toggle-replace')));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), 'needle');
    await tester.enterText(find.byKey(const ValueKey('folder-search-replace')), 'pin');
    await tester.tap(find.byKey(const ValueKey('folder-search-start')));
    await waitForSearch(tester);
    final controller = tester.widget<FolderSearchPanel>(find.byType(FolderSearchPanel)).controller;
    expect(controller.files.length, 3);
    // 미리보기: 바뀔 글이 보인다.
    expect(find.textContaining('pin'), findsWidgets);

    // notes.md 는 결과에서 빼서 그대로 둔다. 목록이 패널보다 길어 먼저 모두 접는다.
    await tester.tap(find.byTooltip('모두 접기'));
    await settle(tester);
    await tester.tap(find.byKey(ValueKey('folder-search-remove-${canonicalPath('${project.path}/notes.md')}')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('folder-search-replace-all')));
    await settle(tester);
    expect(find.textContaining('파일 2개에서 일치 3개'), findsOneWidget);
    expect(find.textContaining('열린 문서 1개'), findsOneWidget);
    expect(find.textContaining('디스크의 파일 1개'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('folder-replace-confirm')));
    // 알림은 모든 파일을 바꾼 뒤에 나온다. 파일 내용만 보고 넘어가면 마무리(원본 복사본 지우기)보다 앞설 수 있다.
    for (var i = 0; i < 100 && find.textContaining('3개를 바꿨습니다').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await waitForSearch(tester);

    expect(File('${project.path}/lib/util.dart').readAsStringSync(), '// pin here\nfinal x = 1; // and pin again\n');
    expect(File('${project.path}/notes.md').readAsStringSync(), 'a needle in notes\n', reason: 'removed from results');
    expect(File('${project.path}/main.dart').readAsStringSync(), contains('needle'), reason: 'open: not saved');
    expect(main!.controller.text, contains('print(pin)'));
    expect(main.dirty, isTrue);
    expect(find.textContaining('3개를 바꿨습니다'), findsOneWidget);
    // 다시 찾으면 남은 것은 결과에서 뺐던 notes.md 뿐이다.
    expect([for (final f in controller.files) f.relative], ['notes.md']);
    main.controller.undo();
    expect(main.controller.text, contains('print(needle)'));
  });

  testWidgets('open documents scope finds text in untitled tabs; a result switches to that tab', (tester) async {
    await pump(tester);
    ws.newFile().controller.text = 'first needle\n';
    await tester.runAsync(() => ws.open('${project.path}/notes.md'));
    await settle(tester);
    await shortcut(tester);
    await tester.tap(find.text('열린 문서'));
    await settle(tester);
    expect(find.byKey(const ValueKey('folder-search-folder')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('folder-search-query')), 'needle');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitForSearch(tester);
    expect(find.text('새 문서 1'), findsWidgets);
    await tester.tap(find.textContaining('first needle'));
    await settle(tester);
    expect(ws.active!.isUntitled, isTrue);
    expect(ws.active!.controller.selectedText, 'needle');
    // 시험 환경(Android 로 친다)에서 편집기 커서 깜빡임이 100 ms 타이머를 건다.
    await tester.pump(const Duration(milliseconds: 200));
  });
}
