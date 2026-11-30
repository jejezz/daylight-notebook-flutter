import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/bracket_highlight.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  testWidgets('the pair is painted without errors as the cursor moves; ⌘⇧\\ jumps', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await EditorSettings.load();
    final root = Directory.systemTemp.createTempSync('dn_brackets_');
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    addTearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });
    final doc = ws.newFile()..controller.text = '한글 f(a, [b]) {\n  x\n}';
    await tester.pumpWidget(
      EditorSettingsScope(
        settings: settings,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BracketHighlight), findsOneWidget);
    doc.focusNode.requestFocus();
    for (final offset in [0, 4, 5, 8, 12, 14]) {
      doc.controller.selection = CodeLineSelection.collapsed(index: 0, offset: offset);
      await tester.pump();
    }
    expect(tester.takeException(), isNull);

    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 4); // |(
    await tester.pump();
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backslash);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await tester.pump();
    expect(doc.controller.selection.extentOffset, 11);
    await tester.pump(const Duration(milliseconds: 600));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
