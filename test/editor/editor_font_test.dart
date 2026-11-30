import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/system_fonts.dart';
import 'package:daylight_notebook/editor/editor_fonts.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_theme.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/settings/settings_dialog.dart';
import 'package:daylight_notebook/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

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

    test('the font list is cleaned and sorted by the shown name', () {
      final fonts = parseSystemFonts([
        {'family': 'Segoe UI'},
        {'family': 'Consolas', 'mono': true},
        {'family': 'consolas'},
        {'family': ''},
        'junk',
        {'family': 'Malgun Gothic', 'name': '맑은 고딕'},
        {'family': 'Wingdings', 'symbol': true},
      ]);
      expect([for (final f in fonts) f.name], ['Consolas', 'Segoe UI', 'Wingdings', '맑은 고딕']);
      expect(fonts.first.mono, isTrue);
      expect(fonts.last.family, 'Malgun Gothic');
      expect(fonts.last.isNamed('malgun gothic'), isTrue);
      expect(fonts.last.isNamed('맑은 고딕'), isTrue);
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

    /// 러너가 보내는 글꼴 목록을 흉내 낸다.
    void installFonts(WidgetTester tester, List<Map<String, Object>> fonts) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(systemFontsChannel, (call) async => fonts);
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(systemFontsChannel, null));
    }

    Future<void> openDialog(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      showSettingsDialog(tester.element(find.byType(WorkspaceScreen)), initial: SettingsSection.editor);
      await settle(tester);
      await tester.pump(); // 글꼴 목록이 온 뒤의 화면
    }

    String fieldText(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('editor-font-name'))).data!;

    const installed = [
      {'family': 'Segoe UI'},
      {'family': 'Consolas', 'mono': true},
      {'family': 'Malgun Gothic', 'name': '맑은 고딕'},
    ];

    Future<void> openPicker(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('editor-font-field')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('editor-font-field')));
      await settle(tester);
    }

    testWidgets('the picker lists installed fonts, tags the fixed-width ones and takes any of them', (tester) async {
      installFonts(tester, installed);
      await openDialog(tester);
      await openPicker(tester);
      for (final family in ['Consolas', 'Segoe UI', 'Malgun Gothic']) {
        expect(find.byKey(ValueKey('editor-font-$family')), findsOneWidget);
      }
      expect(find.text('JetBrains Mono'), findsNothing, reason: 'not installed');
      expect(find.byKey(const ValueKey('editor-font-mono-Consolas')), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-font-mono-Segoe UI')), findsNothing);
      expect(find.text('고정폭'), findsOneWidget);

      // 고정폭이 아닌 글꼴.
      await tester.tap(find.byKey(const ValueKey('editor-font-Segoe UI')));
      await settle(tester);
      expect(find.byKey(const ValueKey('editor-font-list')), findsNothing);
      expect(settings.font.family, 'Segoe UI');
      expect(fieldText(tester), 'Segoe UI');
      expect(find.byKey(const ValueKey('editor-font-missing')), findsNothing);

      // 다시 열면 모두 보인다.
      await openPicker(tester);
      expect(find.byKey(const ValueKey('editor-font-Consolas')), findsOneWidget);
    });

    testWidgets('typing filters the list; Enter takes the match; the stored name is the family', (tester) async {
      installFonts(tester, installed);
      await openDialog(tester);
      await openPicker(tester);
      await tester.enterText(find.byKey(const ValueKey('editor-font-search')), '맑은');
      await settle(tester);
      expect(find.byKey(const ValueKey('editor-font-Consolas')), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(settings.font.family, 'Malgun Gothic');
      expect(fieldText(tester), '맑은 고딕');
    });

    testWidgets('arrow keys move through the list', (tester) async {
      installFonts(tester, installed);
      await openDialog(tester);
      await openPicker(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(settings.font.family, 'Segoe UI');
    });

    testWidgets('a name that is not installed cannot be chosen', (tester) async {
      installFonts(tester, installed);
      settings.setFontFamily('Consolas');
      await openDialog(tester);
      await openPicker(tester);
      await tester.enterText(find.byKey(const ValueKey('editor-font-search')), 'No Such Font');
      await settle(tester);
      expect(find.text('맞는 글꼴이 없습니다'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(settings.font.family, 'Consolas');
    });

    testWidgets('a stored font that is gone is reported until another is chosen', (tester) async {
      installFonts(tester, installed);
      settings.setFontFamily('JetBrains Mono');
      await openDialog(tester);
      expect(find.byKey(const ValueKey('editor-font-missing')), findsOneWidget);
      await tester.ensureVisible(find.text('기본으로'));
      await settle(tester);
      await tester.tap(find.text('기본으로'));
      await settle(tester);
      expect(settings.font.family, isNull);
      expect(find.byKey(const ValueKey('editor-font-missing')), findsNothing);
    });

    testWidgets('without a font list the name is typed, with a warning for a missing one', (tester) async {
      installFonts(tester, const []);
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      showSettingsDialog(tester.element(find.byType(WorkspaceScreen)), initial: SettingsSection.editor);
      await settle(tester);
      await tester.pump(); // 빈 글꼴 목록이 온 뒤의 화면
      expect(find.byKey(const ValueKey('editor-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-font-missing')), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey('editor-font-field')));
      await settle(tester);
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
