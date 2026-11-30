import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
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
  testWidgets('⌘F2 toggles on the cursor line, F2 jumps, a click on the margin toggles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await EditorSettings.load();
    final root = Directory.systemTemp.createTempSync('dn_bm_keys_');
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    addTearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });
    final doc = ws.newFile()..controller.text = 'zero\none\ntwo\nthree';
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
    doc.focusNode.requestFocus();
    doc.controller.selection = const CodeLineSelection.collapsed(index: 2, offset: 1);
    await tester.pump();

    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.sendKeyUpEvent(mod);
    await tester.pump();
    expect(doc.bookmarks, [2]);

    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pump();
    expect(doc.controller.selection.extentIndex, 2);

    // 줄 번호 칸 왼쪽 여백의 셋째 줄(2)을 누르면 꺼진다.
    final margin = tester.getRect(find.byKey(const ValueKey('bookmark-margin')));
    final paragraphs = doc.indicator!.value!.paragraphs;
    final row = paragraphs.firstWhere((p) => p.index == 2);
    await tester.tapAt(Offset(margin.center.dx, margin.top + row.top + row.height / 2));
    await tester.pump();
    expect(doc.bookmarks, isEmpty);
    await tester.pump(const Duration(milliseconds: 600));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
