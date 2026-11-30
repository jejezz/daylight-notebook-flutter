import 'dart:io';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_theme.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/status_bar.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/settings/settings_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  group('language', () {
    test('by extension, file name and first line', () {
      expect(FileLanguage.of('/a/main.dart').id, 'dart');
      expect(FileLanguage.of(r'C:\src\App.TSX').id, 'typescript');
      expect(FileLanguage.of('/x/CMakeLists.txt').id, 'cmake');
      expect(FileLanguage.of('/x/Makefile').id, 'makefile');
      expect(FileLanguage.of('/x/Dockerfile.dev').id, 'dockerfile');
      expect(FileLanguage.of('/x/run', firstLine: '#!/usr/bin/env bash').id, 'bash');
      expect(FileLanguage.of(null, firstLine: '#!/usr/bin/python3').id, 'python');
      expect(FileLanguage.of(null, firstLine: '<?xml version="1.0"?>').id, 'xml');
      expect(FileLanguage.of('/x/notes.txt').isPlain, isTrue);
      expect(FileLanguage.of(null).isPlain, isTrue);
    });

    test('the choice list starts with plain text and has no duplicates', () {
      final all = FileLanguage.all;
      expect(all.first.isPlain, isTrue);
      expect(all.map((l) => l.id).toSet().length, all.length);
      expect(FileLanguage.byId('rust')!.label, 'Rust');
    });
  });

  group('document', () {
    late Directory root;
    late Workspace ws;
    setUp(() {
      root = Directory.systemTemp.createTempSync('dn_hl_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    test('changing the line ending or encoding marks it modified, saving converts', () async {
      File('${root.path}/a.txt').writeAsStringSync('a\nb\n');
      final doc = await ws.open('${root.path}/a.txt');
      expect(doc.dirty, isFalse);
      doc.changeFormat(doc.format.copyWith(lineEnding: LineEnding.crlf, encoding: TextEncoding.cp949));
      expect(doc.dirty, isTrue);
      await ws.save(doc);
      expect(doc.dirty, isFalse);
      expect(File('${root.path}/a.txt').readAsBytesSync(), [0x61, 0x0D, 0x0A, 0x62, 0x0D, 0x0A]);
    });

    test('save as picks the language from the new name unless one was chosen', () async {
      final doc = ws.newFile();
      doc.controller.text = 'void main() {}';
      expect(doc.language.isPlain, isTrue);
      await ws.save(doc, path: '${root.path}/main.dart');
      expect(doc.language.id, 'dart');

      final other = ws.newFile();
      other.chooseLanguage(FileLanguage.byId('sql')!);
      await ws.save(other, path: '${root.path}/q.txt');
      expect(other.language.id, 'sql');
    });

    test('reopen with another encoding replaces the tab', () async {
      File('${root.path}/k.txt').writeAsBytesSync(cp949Encode('한글 문서입니다\n').bytes!);
      final doc = await ws.open('${root.path}/k.txt');
      expect(doc.format.encoding, TextEncoding.cp949);
      final again = await ws.reopen(doc, TextEncoding.utf8);
      expect(ws.documents.single, same(again));
      expect(again.readOnly, isNotNull, reason: 'CP949 bytes are not valid UTF-8');
      final back = await ws.reopen(again, TextEncoding.cp949);
      expect(back.controller.text, '한글 문서입니다\n');
    });
  });

  test('selection size counts only the selected lines', () {
    final c = CodeLineEditingController.fromText('abc\ndefg\nhi');
    c.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 1, extentIndex: 2, extentOffset: 1);
    expect(selectionSize(c), (3, 3 + 5 + 1));
    c.selection = const CodeLineSelection(baseIndex: 1, baseOffset: 3, extentIndex: 1, extentOffset: 1);
    expect(selectionSize(c), (1, 2));
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    expect(selectionSize(c), (0, 0));
    expect(formatSize(1536), '1.5 KB');
  });

  test('every editor theme has its own colors and a fixed brightness; only "app" follows the mode', () {
    for (final theme in EditorColorTheme.values) {
      if (theme == EditorColorTheme.app) {
        expect(theme.style, isNull);
        expect(theme.brightness, isNull);
        continue;
      }
      final background = theme.style!['root']!.backgroundColor;
      expect(background, isNotNull, reason: '$theme');
      expect(ThemeData.estimateBrightnessForColor(background!), theme.brightness, reason: '$theme');
    }
    expect(EditorColorTheme.byName('nope'), EditorColorTheme.app);
    expect(EditorColorTheme.byName('githubDark'), EditorColorTheme.githubDark);
  });

  test('a stored paired theme becomes the side that was showing, once', () async {
    expect(EditorColorTheme.byName('github'), EditorColorTheme.githubLight);
    expect(EditorColorTheme.byName('atomOne', legacy: Brightness.dark), EditorColorTheme.atomOneDark);
    expect(EditorColorTheme.byName('monokai'), EditorColorTheme.monokai);

    SharedPreferences.setMockInitialValues({EditorSettings.colorThemeKey: 'tokyoNight', 'theme_mode': 'dark'});
    expect((await EditorSettings.load()).colorTheme, EditorColorTheme.tokyoNightDark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(EditorSettings.colorThemeKey), 'tokyoNightDark');
    await prefs.setString('theme_mode', 'light');
    expect((await EditorSettings.load()).colorTheme, EditorColorTheme.tokyoNightDark);
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    late EditorSettings editorSettings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      editorSettings = await EditorSettings.load();
      root = Directory.systemTemp.createTempSync('dn_hl_screen_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      EditorSettingsScope(
        settings: editorSettings,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}),
        ),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    testWidgets('status bar shows position, selection, language, encoding and line ending', (tester) async {
      final doc = ws.fromClipboard('first line\nsecond');
      await pump(tester);
      await settle(tester);
      expect(find.text('줄 1, 열 1'), findsOneWidget);
      Finder inStatus(String text) => find.descendant(of: find.byType(StatusBar), matching: find.text(text));
      expect(inStatus('일반 텍스트'), findsOneWidget);
      expect(find.text('UTF-8'), findsOneWidget);
      expect(find.text('LF'), findsOneWidget);

      doc.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 5);
      await settle(tester);
      expect(find.text('줄 1, 열 6  5자 선택'), findsOneWidget);
    });

    testWidgets('language and line ending can be changed from the status bar', (tester) async {
      final doc = ws.fromClipboard('select 1;');
      await pump(tester);
      await settle(tester);

      // 메뉴가 열리는지 본다. 항목 고르기는 메뉴의 onSelected 로 한다 (긴 메뉴는 시험 화면 밖으로 나간다).
      Finder inStatus(String text) => find.descendant(of: find.byType(StatusBar), matching: find.text(text));
      await tester.tap(inStatus('일반 텍스트'));
      await settle(tester);
      expect(find.text('Rust'), findsWidgets);
      // 긴 메뉴가 화면을 넘지 않게 항목은 촘촘하다 (CheckedPopupMenuItem 은 48px).
      final row = find.ancestor(of: find.text('Rust').last, matching: find.byType(PopupMenuItem<FileLanguage>));
      expect(tester.getSize(row).height, lessThanOrEqualTo(30));
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      tester.widget<PopupMenuButton<FileLanguage>>(find.byType(PopupMenuButton<FileLanguage>)).onSelected!(
        FileLanguage.byId('sql')!,
      );
      await settle(tester);
      expect(doc.language.id, 'sql');
      expect(inStatus('SQL'), findsOneWidget);

      tester.widget<PopupMenuButton<LineEnding>>(find.byType(PopupMenuButton<LineEnding>)).onSelected!(LineEnding.crlf);
      await settle(tester);
      expect(doc.format.lineEnding, LineEnding.crlf);
      expect(find.text('CRLF'), findsOneWidget);
    });

    testWidgets('encoding menu converts the save encoding', (tester) async {
      final doc = ws.fromClipboard('x');
      await pump(tester);
      await settle(tester);
      await tester.tap(find.text('UTF-8'));
      await settle(tester);
      expect(find.text('다른 인코딩으로 다시 열기'), findsOneWidget);
      expect(find.text('저장할 인코딩 바꾸기'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      tester.widget<PopupMenuButton<EncodingAction>>(find.byType(PopupMenuButton<EncodingAction>)).onSelected!(
        const SaveAs(TextEncoding.cp949),
      );
      await settle(tester);
      expect(doc.format.encoding, TextEncoding.cp949);
      expect(find.text('CP949'), findsOneWidget);
    });

    testWidgets('other encodings are picked from a list (C-05)', (tester) async {
      final doc = ws.fromClipboard('x');
      await pump(tester);
      await settle(tester);
      await tester.tap(find.text('UTF-8'));
      await settle(tester);
      expect(find.text('그 밖의 인코딩…'), findsNWidgets(2));
      expect(find.text('Shift-JIS'), findsNothing, reason: 'only the common four are in the menu');
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      tester.widget<PopupMenuButton<EncodingAction>>(find.byType(PopupMenuButton<EncodingAction>)).onSelected!(
        const PickOther(reopen: false),
      );
      await settle(tester);
      expect(find.text('저장할 인코딩 바꾸기'), findsOneWidget);
      expect(find.byKey(const ValueKey('dialog-footer-divider')), findsOneWidget);
      expect(find.text('CP932'), findsOneWidget);
      expect(find.text('Windows-1250'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('encoding-shiftJis')));
      await settle(tester);
      expect(doc.format.encoding, TextEncoding.shiftJis);
      expect(find.text('Shift-JIS'), findsOneWidget);
    });

    testWidgets('editor uses the chosen color theme', (tester) async {
      ws.fromClipboard('x');
      await pump(tester);
      await settle(tester);
      Color? background() => tester.widget<CodeEditor>(find.byType(CodeEditor)).style!.backgroundColor;
      final appBackground = background();
      await tester.runAsync(() => editorSettings.setColorTheme(EditorColorTheme.monokai));
      await settle(tester);
      expect(background(), const Color(0xff23241f));
      expect(background(), isNot(appBackground));
    });

    testWidgets('light and dark editor themes can be chosen in either app mode, and keep their colors', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ws.fromClipboard('x');
      Color? background() => tester.widget<CodeEditor>(find.byType(CodeEditor)).style!.backgroundColor;
      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          EditorSettingsScope(
            settings: editorSettings,
            child: MaterialApp(
              theme: ThemeData(brightness: Brightness.light),
              darkTheme: ThemeData(brightness: Brightness.dark),
              themeMode: mode,
              locale: const Locale('ko'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: WorkspaceScreen(workspace: ws, onAbout: () {}),
            ),
          ),
        );
        await settle(tester);
        showSettingsDialog(tester.element(find.byType(WorkspaceScreen)), initial: SettingsSection.editor);
        await settle(tester);
        expect(find.text('밝은 테마'), findsOneWidget);
        expect(find.text('어두운 테마'), findsOneWidget);
        for (final theme in EditorColorTheme.values) {
          expect(find.byKey(ValueKey('editor-theme-${theme.name}')), findsOneWidget, reason: '$mode $theme');
        }
        await tester.ensureVisible(find.byKey(const ValueKey('editor-theme-githubLight')));
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('editor-theme-githubLight')));
        await settle(tester);
        await tester.tap(find.text('닫기'));
        await settle(tester);
        expect(background(), EditorColorTheme.githubLight.style!['root']!.backgroundColor, reason: '$mode');
      }
    });

    testWidgets('settings dialog lists editor themes and saves the choice', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      final context = tester.element(find.byType(WorkspaceScreen));
      showSettingsDialog(context, initial: SettingsSection.editor);
      await settle(tester);
      expect(find.text('앱 색 따르기'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('editor-theme-nord')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('editor-theme-nord')));
      await settle(tester);
      expect(editorSettings.colorTheme, EditorColorTheme.nord);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(EditorSettings.colorThemeKey), 'nord');
    });
  });
}
