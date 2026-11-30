// 화면에서 본 전체 화면(V-13), 변환 도구(E-10), 자동 저장 설정(F-12).

import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/text/convert.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_toolbar.dart';
import 'package:daylight_notebook/editor/status_bar.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/window/full_screen.dart';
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
  late List<bool> applied;
  late FullScreenController fullScreen;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_m5_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    applied = [];
    fullScreen = FullScreenController((on) async => applied.add(on));
  });
  tearDown(() async {
    ws.dispose();
    fullScreen.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      EditorSettingsScope(
        settings: settings,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(
            workspace: ws,
            onAbout: () {},
            fullScreen: fullScreen,
            autoSaveDelay: const Duration(milliseconds: 50),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  EditorCommandHost host(WidgetTester tester) => tester.state(find.byType(WorkspaceScreen)) as EditorCommandHost;
  Finder key(String name) => find.byKey(ValueKey(name));

  testWidgets('F11 hides the app bar, toolbar and status bar; the button brings them back', (tester) async {
    ws.newFile();
    await pump(tester);
    expect(find.byType(AppBar), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.f11);
    await settle(tester);
    expect(applied, [true]);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(EditorToolbar), findsNothing);
    expect(find.byType(StatusBar), findsNothing);
    expect(key('tabs-0'), findsOneWidget);
    expect(find.textContaining('F11 로 나갑니다'), findsOneWidget);

    await tester.tap(key('exit-full-screen'));
    await settle(tester);
    expect(applied, [true, false]);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(StatusBar), findsOneWidget);

    // OS 쪽에서 바꾼 것도 따라간다.
    fullScreen.value = true;
    await settle(tester);
    expect(find.byType(AppBar), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('a conversion replaces the selection and can be undone; problems are told', (tester) async {
    final doc = ws.newFile();
    doc.controller.text = 'key=한글\nrest';
    await pump(tester);
    doc.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 4, extentIndex: 0, extentOffset: 6);

    host(tester).convert(doc, TextConversion.base64Encode);
    await settle(tester);
    expect(doc.controller.text, 'key=7ZWc6riA\nrest');
    expect(doc.controller.selectedText, '7ZWc6riA');
    host(tester).convert(doc, TextConversion.base64Decode);
    await settle(tester);
    expect(doc.controller.text, 'key=한글\nrest');

    host(tester).convert(doc, TextConversion.timestampToDate);
    await settle(tester);
    expect(find.text('유닉스 타임스탬프(숫자)가 아닙니다.'), findsOneWidget);
    expect(doc.controller.text, 'key=한글\nrest');

    doc.controller.undo();
    expect(doc.controller.text, 'key=7ZWc6riA\nrest');

    ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).removeCurrentSnackBar();
    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    host(tester).convert(doc, TextConversion.urlEncode);
    await settle(tester);
    expect(find.text('바꿀 글을 먼저 선택하세요.'), findsOneWidget);
  });

  testWidgets('the hash dialog shows the selection, or the whole document', (tester) async {
    final doc = ws.newFile();
    doc.controller.text = 'abc\nxyz';
    await pump(tester);
    doc.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 3);
    host(tester).showHashes(doc);
    await settle(tester);
    expect(find.text('고른 글의 해시'), findsOneWidget);
    expect(find.text('900150983cd24fb0d6963f7d28e17f72'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await settle(tester);

    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    host(tester).showHashes(doc);
    await settle(tester);
    expect(find.text('문서 전체의 해시'), findsOneWidget);
    expect(find.text(hashesOf('abc\nxyz').first.$2), findsOneWidget);
  });

  testWidgets('turning auto save on in settings saves the changed file', (tester) async {
    final file = File('${root.path}/a.txt')..writeAsStringSync('one');
    await pump(tester);
    final doc = (await tester.runAsync(() => ws.open(file.path)))!;
    doc.controller.text = 'two';
    await settle(tester);
    expect(file.readAsStringSync(), 'one');

    settings.setAutoSave(true);
    for (var i = 0; i < 100 && doc.dirty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(doc.dirty, isFalse);
    expect(file.readAsStringSync(), 'two');
    expect((await EditorSettings.load()).autoSave, isTrue);
  });
}
