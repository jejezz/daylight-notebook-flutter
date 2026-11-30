import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_toolbar.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_toolbar_');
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

  Finder inToolbar(Finder matching) => find.descendant(of: find.byType(EditorToolbar), matching: matching);
  Finder key(String name) => find.byKey(ValueKey(name));

  testWidgets('the toolbar sits under the tabs: language on the left, document buttons on the right', (tester) async {
    final doc = ws.fromClipboard('# title');
    doc.chooseLanguage(FileLanguage.byId('markdown')!);
    await pump(tester);
    await settle(tester);

    expect(inToolbar(find.text('Markdown')), findsOneWidget);
    final tabs = tester.getRect(key('tabs-0'));
    final bar = tester.getRect(find.byType(EditorToolbar));
    expect(bar.top, greaterThanOrEqualTo(tabs.bottom));
    expect(tester.getRect(find.byType(CodeEditor)).top, greaterThanOrEqualTo(bar.bottom));

    // 왼쪽부터 배율, 모두 접기, 모두 펴기, 미리 보기, 나란히, 저장.
    final order = ['toolbar-zoom', 'fold-all', 'unfold-all', 'preview-toggle', 'split-preview-toggle', 'save-button'];
    final lefts = [for (final k in order) tester.getTopLeft(key(k)).dx];
    expect(lefts, [...lefts]..sort());
    expect(key('format-button'), findsNothing, reason: 'Markdown has no formatter');

    // 문서의 단추는 앱 바에 없다.
    expect(find.descendant(of: find.byType(AppBar), matching: key('save-button')), findsNothing);
    expect(find.descendant(of: find.byType(AppBar), matching: key('preview-toggle')), findsNothing);
  });

  testWidgets('preview hides the folding buttons; JSON gets a format button that formats', (tester) async {
    final doc = ws.fromClipboard('{"a":1}');
    doc.chooseLanguage(FileLanguage.byId('json')!);
    await pump(tester);
    await settle(tester);
    await tester.tap(key('format-button'));
    await settle(tester);
    expect(doc.controller.text, contains('"a": 1'));

    doc.chooseLanguage(FileLanguage.byId('markdown')!);
    await settle(tester);
    await tester.tap(key('preview-toggle'));
    await settle(tester);
    expect(doc.preview, isTrue);
    expect(key('fold-all'), findsNothing);
    expect(key('preview-toggle'), findsOneWidget);
  });

  testWidgets('each split pane has its own toolbar and its buttons act on that pane', (tester) async {
    final left = ws.fromClipboard('left');
    final right = ws.fromClipboard('right');
    ws.moveToOtherPane(right);
    await pump(tester);
    await settle(tester);
    expect(find.byType(EditorToolbar), findsNWidgets(2));
    expect(ws.focusedPane, 1);

    final leftBar = find.descendant(of: key('pane-0'), matching: key('fold-all'));
    await tester.tap(leftBar);
    await settle(tester);
    expect(ws.focusedPane, 0);
    expect(ws.active, same(left));
    expect(tester.takeException(), isNull);
  });
}
