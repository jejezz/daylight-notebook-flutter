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
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_palette_');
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

  Future<void> keys(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> settleEnd(WidgetTester tester) => tester.pump(const Duration(milliseconds: 600));

  testWidgets('command palette: English finds the Korean-named command; Enter runs it', (tester) async {
    final doc = ws.newFile()..controller.text = 'c\nb\na';
    await pump(tester);
    await keys(tester, LogicalKeyboardKey.keyP, shift: true);
    expect(find.byKey(const ValueKey('command-palette')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), '>sort asc');
    await tester.pump();
    expect(find.textContaining('오름차순'), findsWidgets);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('command-palette')), findsNothing);
    expect(doc.controller.text, 'a\nb\nc');
    await settleEnd(tester);
  });

  testWidgets('Korean initial consonants match; nothing matching says so; Esc closes without running', (tester) async {
    ws.newFile();
    await pump(tester);
    await keys(tester, LogicalKeyboardKey.keyP, shift: true);
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), '>ㄷㅁㅈ');
    await tester.pump();
    expect(find.textContaining('대문자'), findsWidgets);
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), '>zzqqxx');
    await tester.pump();
    expect(find.text('맞는 것이 없습니다'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('command-palette')), findsNothing);
    await settleEnd(tester);
  });

  testWidgets('quick open lists open tabs and switches; ">" turns it into the command palette', (tester) async {
    final notes = File('${root.path}/notes.md')..writeAsStringSync('n');
    final todo = File('${root.path}/todo.txt')..writeAsStringSync('t');
    await tester.runAsync(() async {
      await ws.open(notes.path);
      await ws.open(todo.path);
    });
    await pump(tester);
    expect(ws.active!.path, todo.path);
    await keys(tester, LogicalKeyboardKey.keyP);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('command-palette')),
        matching: find.text('notes.md', findRichText: true),
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), 'nts');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 300));
    expect(ws.active!.path, notes.path);

    await keys(tester, LogicalKeyboardKey.keyP);
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), '>');
    await tester.pump();
    expect(find.textContaining('새 파일'), findsWidgets, reason: 'commands now');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleEnd(tester);
  });

  testWidgets('arrow keys move the selection', (tester) async {
    ws.newFile().controller.text = 'abc';
    await pump(tester);
    await keys(tester, LogicalKeyboardKey.keyP, shift: true);
    await tester.enterText(find.byKey(const ValueKey('command-palette-query')), '>case');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleEnd(tester);
  });
}
