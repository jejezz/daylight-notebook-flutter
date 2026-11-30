import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/huge_text_view.dart';
import 'package:daylight_notebook/viewers/viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late File log;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_log_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    log = File('${root.path}/app.log')
      ..writeAsStringSync(
        '10:00 INFO start\n10:01 WARN disk almost full\n10:02 ERROR disk failed\n10:03 DEBUG retry\n10:04 ERROR network down\n',
      );
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> waitFor(WidgetTester tester, bool Function() done, {int tries = 150}) async {
    for (var i = 0; i < tries && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20)); // 따라가기 타이머는 시험의 가짜 시간으로 돈다
    }
  }

  Future<void> openLog(WidgetTester tester) async {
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
    await tester.runAsync(() => ws.open(log.path));
    await tester.pump();
    ws.active!.setViewMode(ViewMode.view);
    await tester.pump();
    await waitFor(tester, () => find.textContaining('10:00 INFO').evaluate().isNotEmpty);
  }

  /// 줄 목록에 보이는 글들 (줄 번호 칸 빼고).
  List<String> shown(WidgetTester tester) => [
    for (final e
        in find.descendant(of: find.byKey(const ValueKey('huge-rows')), matching: find.byType(RichText)).evaluate())
      if ((e.widget as RichText).text.toPlainText() case final t when t.contains(':')) t,
  ];

  /// 그 줄 글의 글자색 (Text.rich 는 기본 모양의 뿌리 아래에 우리 조각을 둔다).
  Color? colorOf(WidgetTester tester, String text) {
    final rich = tester.widget<RichText>(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text));
    Color? color;
    rich.text.visitChildren((span) {
      if (span is TextSpan && span != rich.text && span.toPlainText() == text) {
        color = span.style?.color;
        return false;
      }
      return true;
    });
    return color;
  }

  testWidgets('a .log file opens in the editor; 👁 shows the log view with level colours', (tester) async {
    await openLog(tester);
    expect(find.byType(HugeTextView), findsOneWidget);
    final context = tester.element(find.byType(HugeTextView));
    final scheme = Theme.of(context).colorScheme;
    expect(colorOf(tester, '10:02 ERROR disk failed'), scheme.error);
    expect(colorOf(tester, '10:03 DEBUG retry'), scheme.onSurfaceVariant);
    expect(colorOf(tester, '10:00 INFO start'), isNot(scheme.error));
    await tester.tap(find.byKey(const ValueKey('huge-level-colors')));
    await tester.pump();
    expect(colorOf(tester, '10:02 ERROR disk failed'), isNot(scheme.error));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('filter by level, by text, or both', (tester) async {
    await openLog(tester);
    await tester.tap(find.byKey(const ValueKey('huge-level-ERROR')));
    await waitFor(tester, () => shown(tester).length == 2);
    expect(shown(tester), ['10:02 ERROR disk failed', '10:04 ERROR network down']);
    expect(find.text('2줄 걸림'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('huge-filter')), 'disk');
    await tester.pump(const Duration(milliseconds: 350));
    await waitFor(tester, () => shown(tester).length == 1);
    expect(shown(tester), ['10:02 ERROR disk failed'], reason: 'ERROR and "disk"');

    await tester.tap(find.byKey(const ValueKey('huge-level-ERROR')));
    await waitFor(tester, () => shown(tester).length == 2);
    expect(shown(tester), ['10:01 WARN disk almost full', '10:02 ERROR disk failed']);

    await tester.enterText(find.byKey(const ValueKey('huge-filter')), '');
    await tester.pump(const Duration(milliseconds: 350));
    await waitFor(tester, () => shown(tester).length == 5);
    expect(shown(tester), hasLength(5));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('following picks up appended lines (and filters them); a truncated log is read again', (tester) async {
    await openLog(tester);
    await tester.tap(find.byKey(const ValueKey('huge-level-ERROR')));
    await waitFor(tester, () => shown(tester).length == 2);
    await tester.tap(find.byKey(const ValueKey('huge-follow')));
    await tester.pump();
    expect(find.textContaining('따라가는 중'), findsOneWidget);

    log.writeAsStringSync('10:05 INFO ok\n10:06 ERROR again\n', mode: FileMode.append);
    await waitFor(tester, () => shown(tester).contains('10:06 ERROR again'), tries: 200);
    expect(shown(tester), ['10:02 ERROR disk failed', '10:04 ERROR network down', '10:06 ERROR again']);

    await tester.tap(find.byKey(const ValueKey('huge-level-ERROR')));
    await waitFor(tester, () => shown(tester).length == 7);
    expect(shown(tester).last, '10:06 ERROR again');

    log.writeAsStringSync('11:00 INFO rotated\n');
    await waitFor(tester, () => shown(tester).length == 1, tries: 200);
    expect(shown(tester), ['11:00 INFO rotated']);
    await tester.tap(find.byKey(const ValueKey('huge-follow')));
    await tester.pump(const Duration(milliseconds: 600));
  });
}
