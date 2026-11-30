import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/csv_view.dart';
import 'package:daylight_notebook/viewers/viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_csv_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  Future<void> openTable(WidgetTester tester, String name, String text) async {
    await pump(tester);
    File('${root.path}/$name').writeAsStringSync(text);
    await tester.runAsync(() => ws.open('${root.path}/$name'));
    ws.active!.setViewMode(ViewMode.view);
    await settle(tester);
  }

  /// 행 번호 칸을 뺀 데이터 칸들의 글, 위에서부터.
  List<String> column(WidgetTester tester, String first) {
    final cells = find.descendant(of: find.byKey(const ValueKey('csv-rows')), matching: find.byType(Text));
    return [for (final e in cells.evaluate()) (e.widget as Text).data!];
  }

  testWidgets('a CSV opens as source and 👁 shows a table with its header and size', (tester) async {
    await openTable(tester, 'fruit.csv', 'name;price\napple;3\npear;10\nfig;2\n');
    expect(find.byType(CsvView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
    expect(find.text('3행 × 2열'), findsOneWidget);
    expect(find.text('name'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
    expect(tester.widget<SegmentedButton<String>>(find.byKey(const ValueKey('csv-delimiter'))).selected, {';'});
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the header sorts: ascending (as numbers), descending, then back to file order', (tester) async {
    await openTable(tester, 'fruit.csv', 'name,price\napple,3\npear,10\nfig,2\n');
    List<String> names() => column(tester, 'name').where((t) => ['apple', 'pear', 'fig'].contains(t)).toList();
    expect(names(), ['apple', 'pear', 'fig']);
    await tester.tap(find.byKey(const ValueKey('csv-header-1')));
    await settle(tester);
    expect(names(), ['fig', 'apple', 'pear']);
    await tester.tap(find.byKey(const ValueKey('csv-header-1')));
    await settle(tester);
    expect(names(), ['pear', 'apple', 'fig']);
    await tester.tap(find.byKey(const ValueKey('csv-header-1')));
    await settle(tester);
    expect(names(), ['apple', 'pear', 'fig']);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('clicking a cell shows its whole value; the delimiter and header can be changed', (tester) async {
    await openTable(tester, 'a.csv', 'a,b\n1,"long, quoted value"\n');
    await tester.tap(find.text('long, quoted value'));
    await settle(tester);
    expect(find.text('1행 2열: long, quoted value'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('csv-header-toggle')));
    await settle(tester);
    expect(find.text('2행 × 2열'), findsOneWidget);
    expect(find.text('A'), findsOneWidget, reason: 'columns are lettered without a header');

    await tester.tap(find.text('|'));
    await settle(tester);
    expect(find.text('2행 × 1열'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('freezing keeps the first column on the left; an unclosed quote is reported', (tester) async {
    await openTable(tester, 'a.csv', 'id,name\n1,"open\n');
    expect(find.textContaining('따옴표가 닫히지 않았습니다'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('csv-freeze')));
    await settle(tester);
    // 고정한 열은 옆으로 미는 쪽(csv-rows) 밖에 있다.
    expect(find.descendant(of: find.byKey(const ValueKey('csv-rows')), matching: find.text('1')), findsNothing);
    expect(find.text('id'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('side by side: the table follows edits', (tester) async {
    await openTable(tester, 't.tsv', 'a\tb\n1\t2\n');
    ws.active!.setViewMode(ViewMode.split);
    await settle(tester);
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(tester.widget<SegmentedButton<String>>(find.byKey(const ValueKey('csv-delimiter'))).selected, {'\t'});
    ws.active!.controller.text = 'a\tb\n1\t2\n3\t4\n';
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('2행 × 2열'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
