import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_fonts.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_theme.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/settings/settings_dialog.dart';
import 'package:daylight_notebook/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('settings', () {
    test('defaults, limits and persistence', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await EditorSettings.load();
      expect(s.font, const EditorFont());
      s.setFontFamily('  JetBrains Mono  ');
      s.setLineHeight(1.73);
      s.setLigatures(true);
      expect(s.font, const EditorFont(family: 'JetBrains Mono', lineHeight: 1.7, ligatures: true));
      s.setLineHeight(9);
      expect(s.font.lineHeight, EditorFont.maxLineHeight);
      await Future<void>.delayed(Duration.zero);
      expect((await EditorSettings.load()).font, const EditorFont(family: 'JetBrains Mono', lineHeight: 2.0, ligatures: true));

      s.setFontFamily('');
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(EditorSettings.fontFamilyKey), isFalse);
      expect((await EditorSettings.load()).font.family, isNull);
    });
  });

  group('style', () {
    test('default font chain, chosen font first with the default behind it', () {
      final base = editorTextStyle();
      expect(base.fontFamily, AppFonts.mono.fontFamily);
      expect(base.height, 1.5);
      final chosen = editorTextStyle(1.2, const EditorFont(family: 'D2Coding', lineHeight: 1.8));
      expect(chosen.fontFamily, 'D2Coding');
      expect(chosen.fontFamilyFallback!.first, AppFonts.mono.fontFamily);
      expect(chosen.fontFamilyFallback, containsAll(AppFonts.fallback));
      expect(chosen.fontSize, closeTo(13 * 1.2, 0.001));
      expect(chosen.height, 1.8);
    });

    test('ligatures are off unless turned on', () {
      expect(const EditorFont().fontFeatures, contains(const FontFeature.disable('liga')));
      expect(const EditorFont(ligatures: true).fontFeatures, isEmpty);
    });

    test('suggestions per OS put the system fonts first', () {
      expect(suggestedEditorFonts(os: 'macos').first, 'Menlo');
      expect(suggestedEditorFonts(os: 'windows').first, 'Consolas');
      expect(suggestedEditorFonts(os: 'linux').first, 'DejaVu Sans Mono');
      expect(suggestedEditorFonts(os: 'macos'), contains('D2Coding'));
    });

    test('a font that does not exist is reported as missing', () {
      expect(isFontInstalled('Daylight Font That Does Not Exist'), isFalse);
    });
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    late EditorSettings settings;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await EditorSettings.load();
      root = Directory.systemTemp.createTempSync('dn_font_');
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
          home: WorkspaceScreen(workspace: ws, onAbout: () {}),
        ),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    testWidgets('the editor follows font, line spacing and ligature settings', (tester) async {
      ws.fromClipboard('a != b');
      await pump(tester);
      await settle(tester);
      CodeEditorStyle style() => tester.widget<CodeEditor>(find.byType(CodeEditor)).style!;
      expect(style().fontFeatures, contains(const FontFeature.disable('liga')));

      settings.setFontFamily('Fira Code');
      settings.setLineHeight(1.2);
      settings.setLigatures(true);
      await settle(tester);
      expect(style().fontFamily, 'Fira Code');
      expect(style().fontHeight, 1.2);
      expect(style().fontFeatures, isEmpty);
    });

    testWidgets('settings dialog edits the font and warns about a missing one', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      showSettingsDialog(tester.element(find.byType(WorkspaceScreen)), initial: SettingsSection.editor);
      await settle(tester);
      expect(find.byKey(const ValueKey('editor-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-font-missing')), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('editor-font-field')), 'No Such Mono');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(settings.font.family, 'No Such Mono');
      expect(find.byKey(const ValueKey('editor-font-missing')), findsOneWidget);

      await tester.ensureVisible(find.text('기본으로'));
      await settle(tester);
      await tester.tap(find.text('기본으로'));
      await settle(tester);
      expect(settings.font.family, isNull);
      expect(find.byKey(const ValueKey('editor-font-missing')), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey('editor-ligatures')));
      await tester.tap(find.byKey(const ValueKey('editor-ligatures')));
      await settle(tester);
      expect(settings.font.ligatures, isTrue);
    });
  });
}
