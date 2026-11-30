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

/// 편집기에 포커스가 있을 때도 줄 작업·대소문자 단축키가 명령에 닿는지 (편집기가 먼저 키를 받는다).
void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_edit_keys_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('join, duplicate and case keys work while the editor has focus', (tester) async {
    final doc = ws.newFile();
    doc.controller.text = 'hello\n  world';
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
    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 2);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.keyJ);
    expect(doc.controller.text, 'hello world');
    await press(tester, LogicalKeyboardKey.keyD, shift: true);
    expect(doc.controller.text, 'hello world\nhello world');
    doc.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
    await press(tester, LogicalKeyboardKey.keyU, shift: true);
    expect(doc.controller.text, 'HELLO world\nhello world');
    await press(tester, LogicalKeyboardKey.keyU);
    expect(doc.controller.text, 'hello world\nhello world');
    // 시험 환경(Android 로 친다)에서 커서 깜빡임이 100 ms 타이머를 건다.
    await tester.pump(const Duration(milliseconds: 200));
  });
}
