import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/structure_view.dart';
import 'package:daylight_notebook/viewers/viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_tree_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> openTree(WidgetTester tester, String name, String text) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
    File('${root.path}/$name').writeAsStringSync(text);
    await tester.runAsync(() => ws.open('${root.path}/$name'));
    ws.active!.setViewMode(ViewMode.view);
    await settle(tester);
  }

  // 아이콘(펼침 표시)도 RichText 라 글자 영역(U+E000–)만 든 것은 뺀다.
  String rowsText(WidgetTester tester) => [
    for (final e
        in find.descendant(of: find.byKey(const ValueKey('tree-rows')), matching: find.byType(RichText)).evaluate())
      if ((e.widget as RichText).text.toPlainText() case final t when t.runes.any((r) => r < 0xE000 || r > 0xF8FF)) t,
  ].join(' | ');

  testWidgets('a JSON file shows a tree two levels deep; carets open and close', (tester) async {
    await openTree(tester, 'a.json', '{"name": "x", "tags": ["a", "b"], "deep": {"inner": {"z": 1}}}');
    expect(find.byType(StructureView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
    final text = rowsText(tester);
    expect(text, contains('{3}'));
    expect(text, contains('name: "x"'));
    expect(text, contains('tags: [2]'));
    expect(text, contains('[0]  "a"'));
    expect(text, contains('deep: {1}'));
    expect(text, isNot(contains('z: 1')), reason: 'deeper levels start closed');
    await tester.tap(find.byKey(const ValueKey('tree-expand-all')));
    await settle(tester);
    expect(rowsText(tester), contains('z: 1'));
    await tester.tap(find.byKey(const ValueKey('tree-collapse-all')));
    await settle(tester);
    expect(rowsText(tester), '{3}');
    await tester.tap(find.byKey(const ValueKey('tree-caret-0')));
    await settle(tester);
    expect(rowsText(tester), contains('name: "x"'));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('selecting shows and copies the path; double-click goes to the source', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    await openTree(tester, 'a.json', '{\n  "users": [\n    {"id": 7}\n  ]\n}\n');
    await tester.tap(find.byKey(const ValueKey('tree-expand-all')));
    await settle(tester);
    await tester.tap(find.text('id: 7'));
    await settle(tester);
    expect(find.text(r'$.users[0].id'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tree-copy-path')));
    await settle(tester);
    expect(clipboard, r'$.users[0].id');

    await tester.tap(find.byKey(const ValueKey('tree-reveal')));
    await settle(tester);
    final doc = ws.active!;
    expect(doc.viewMode, ViewMode.edit);
    expect((doc.controller.selection.extentIndex, doc.controller.selection.extentOffset), (2, 11));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('XML: elements with attributes and inline text; repeated names get numbered paths', (tester) async {
    await openTree(tester, 'c.xml', '<catalog><book id="1">One</book><book id="2">Two</book></catalog>');
    final text = rowsText(tester);
    expect(text, contains('<catalog>  2'));
    expect(text, contains('<book>  One'));
    await tester.tap(find.text('<book>  Two'));
    await settle(tester);
    expect(find.text('/catalog/book[2]'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a broken file says where and why, and goes there', (tester) async {
    await openTree(tester, 'bad.json', '{\n  "a": 1,\n}\n');
    expect(find.byKey(const ValueKey('tree-error')), findsOneWidget);
    expect(find.textContaining('3줄 1열'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tree-error-reveal')));
    await settle(tester);
    expect(ws.active!.viewMode, ViewMode.edit);
    expect(ws.active!.controller.selection.extentIndex, 2);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('HTML and JSONC have no tree', (tester) async {
    await openTree(tester, 'p.html', '<p>hi<br></p>');
    expect(viewerFor(ws.active!), isNull);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
