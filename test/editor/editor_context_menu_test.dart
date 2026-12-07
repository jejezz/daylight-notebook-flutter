import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_context_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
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
          home: WorkspaceScreen(workspace: ws, onAbout: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<void> rightClick(WidgetTester tester) async {
    await tester.tapAt(tester.getTopLeft(find.byType(CodeEditor)) + const Offset(200, 12), buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('right click opens a menu that works on the selection', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    final doc = ws.fromClipboard('a' * 200);
    await pump(tester);
    doc.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 100);

    await rightClick(tester);
    expect(key('context-menu-cut'), findsOneWidget);
    await tester.tap(key('context-menu-copy'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(clipboard, 'a' * 100);
    expect(key('context-menu-copy'), findsNothing);

    await rightClick(tester);
    await tester.tap(key('context-menu-case'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(key('context-menu-edit.upperCase'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(doc.controller.text, 'A' * 100 + 'a' * 100);

    // Esc 로 닫힌다.
    await rightClick(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(key('context-menu-copy'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('right click keeps a selection it is on and moves the caret elsewhere', (tester) async {
    final doc = ws.fromClipboard(['x' * 200, 'y' * 200].join(String.fromCharCode(10)));
    await pump(tester);
    const all = CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 1, extentOffset: 200);
    final editor = tester.getRect(find.byType(CodeEditor));

    // 첫 줄 위: 선택 안.
    final onText = Offset(editor.left + 200, editor.top + 12);
    doc.controller.selection = all;
    await tester.tapAt(onText, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(doc.controller.selection, all);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));

    // 선택 밖: 커서만 옮긴다.
    doc.controller.selection = const CodeLineSelection(baseIndex: 1, baseOffset: 0, extentIndex: 1, extentOffset: 3);
    await tester.tapAt(onText, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(doc.controller.selection.isCollapsed, isTrue);
    expect(doc.controller.selection.extentIndex, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('a click elsewhere in the editor closes the menu', (tester) async {
    final doc = ws.fromClipboard('a' * 200);
    await pump(tester);
    const picked = CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 100);
    doc.controller.selection = picked;
    final editor = tester.getRect(find.byType(CodeEditor));

    // 글 위와 빈 곳 모두. 메뉴는 (200, 12) 에서 오른쪽 아래로 열린다.
    for (final at in [Offset(editor.right - 60, editor.top + 12), Offset(editor.left + 100, editor.bottom - 40)]) {
      doc.controller.selection = picked;
      await rightClick(tester);
      expect(key('context-menu-copy'), findsOneWidget);
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 500));
      expect(key('context-menu-copy'), findsNothing, reason: '$at');
      expect(doc.controller.selection.isCollapsed, isTrue, reason: '$at');
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('a read-only document cannot cut or paste from the menu', (tester) async {
    final doc = ws.fromClipboard('locked');
    doc.toggleReadOnly();
    await pump(tester);
    await rightClick(tester);
    bool enabled(String name) => tester.widget<MenuItemButton>(key(name)).onPressed != null;
    expect(enabled('context-menu-cut'), isFalse);
    expect(enabled('context-menu-paste'), isFalse);
    expect(enabled('context-menu-copy'), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
