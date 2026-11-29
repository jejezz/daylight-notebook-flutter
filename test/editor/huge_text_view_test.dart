import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/huge_text_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late File big;

  setUpAll(() {
    // 60 MB: 50 MB 를 넘는 글 (한 줄 약 60바이트 × 100만 줄).
    root = Directory.systemTemp.createTempSync('dn_hugev_');
    big = File('${root.path}/big.log');
    final sink = big.openSync(mode: FileMode.write);
    final buf = StringBuffer();
    for (var i = 0; i < 1000000; i++) {
      buf.write('2026-11-29 12:00:00 INFO line ${i.toString().padLeft(7, '0')} 한글 로그 메시지\n');
      if (buf.length > 1 << 20) {
        sink.writeStringSync(buf.toString());
        buf.clear();
      }
    }
    sink.writeStringSync(buf.toString());
    sink.closeSync();
  });
  tearDownAll(() => root.deleteSync(recursive: true));

  setUp(() => ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false));
  tearDown(() => ws.dispose());

  Future<void> waitFor(WidgetTester tester, bool Function() done, {int tries = 300}) async {
    for (var i = 0; i < tries && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  String status(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('huge-status'))).data!;

  testWidgets('a 60 MB text file opens as a huge read-only view: first lines at once, then the full count', (
    tester,
  ) async {
    expect(big.lengthSync(), greaterThan(50 * 1024 * 1024));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
    final watch = Stopwatch()..start();
    await tester.runAsync(() => ws.open(big.path));
    await tester.pump();
    await waitFor(tester, () => find.textContaining('line 0000000').evaluate().isNotEmpty);
    final firstScreen = watch.elapsed;
    final doc = ws.active!;
    expect(doc.huge, isNotNull);
    expect(doc.viewOnly, isTrue);
    expect(doc.huge!.encoding, TextEncoding.utf8);
    expect(find.byType(HugeTextView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
    expect(find.textContaining('line 0000000 한글'), findsOneWidget);
    expect(firstScreen, lessThan(const Duration(seconds: 3)), reason: 'first screen took $firstScreen');

    await waitFor(tester, () => status(tester).startsWith('1,000,001줄'));
    expect(status(tester), startsWith('1,000,001줄')); // 끝 줄바꿈 뒤의 빈 줄까지
    expect(status(tester), contains('UTF-8'));

    // 줄로 가기, 고르기, 복사.
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    await tester.enterText(find.byKey(const ValueKey('huge-goto')), '777777');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitFor(tester, () => find.textContaining('line 0777776').evaluate().isNotEmpty);
    expect(find.textContaining('line 0777776'), findsOneWidget);
    expect(find.text('777777'), findsWidgets);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    final mod = Platform.isMacOS ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(mod);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(clipboard, contains('line 0777776'));
    expect(clipboard, contains('line 0777777'));
    expect(find.text('2줄을 복사했습니다.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
