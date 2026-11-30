import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/viewers/markdown_view.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/theme/app_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorMenuHub hub;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_md_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    hub = EditorMenuHub();
  });
  tearDown(() async {
    ws.dispose();
    hub.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WorkspaceScreen(workspace: ws, onAbout: () {}, menuHub: hub),
    ),
  );
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> openFile(WidgetTester tester, String name, String text) async {
    final f = File('${root.path}/$name')..writeAsStringSync(text);
    await tester.runAsync(() => ws.open(f.path));
    await settle(tester);
  }

  testWidgets('a Markdown file can be previewed and switched back to editing', (tester) async {
    await pump(tester);
    await openFile(tester, 'readme.md', '# 제목입니다\n\n- 항목 하나\n- **굵게**\n');
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(hub.value!.commands[CommandIds.markdownPreview].enabled, isTrue);

    await tester.tap(find.byKey(const ValueKey('preview-toggle')));
    await settle(tester);
    expect(find.byType(MarkdownView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing, reason: 'the editor is kept but hidden');
    expect(find.byType(CodeEditor, skipOffstage: false), findsOneWidget);
    expect(find.text('제목입니다'), findsOneWidget);
    expect(find.byTooltip('편집으로 돌아가기'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview-toggle')));
    await settle(tester);
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(ws.active!.controller.text, '# 제목입니다\n\n- 항목 하나\n- **굵게**\n', reason: 'preview never changes the text');
  });

  testWidgets('the shortcut toggles preview; other languages have no preview', (tester) async {
    await pump(tester);
    await openFile(tester, 'notes.txt', '# not markdown');
    expect(find.byKey(const ValueKey('preview-toggle')), findsNothing);
    expect(hub.value!.commands[CommandIds.markdownPreview].enabled, isFalse);

    await openFile(tester, 'b.markdown', 'hello **world**');
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await settle(tester);
    expect(ws.active!.preview, isTrue);
    expect(find.byType(MarkdownView), findsOneWidget);
  });

  testWidgets('a relative image without a folder shows its text instead', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: const Scaffold(body: MarkdownView(text: '![로고](logo.png)')),
      ),
    );
    await settle(tester);
    expect(find.text('(이미지: 로고)'), findsOneWidget);
  });

  testWidgets('task list boxes are drawn with Phosphor icons, not Material', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ko'),
        home: const Scaffold(body: MarkdownView(text: '- [x] done\n- [ ] todo\n')),
      ),
    );
    await settle(tester);
    final boxes = tester.widgetList<AppIcon>(find.byType(AppIcon)).map((i) => i.icon).toList();
    expect(boxes, [AppIcons.checkSquare, AppIcons.square]);
  });
}
