import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/hex_view.dart';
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
    root = Directory.systemTemp.createTempSync('dn_hexv_');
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

  /// 진짜 파일 읽기(쪽 읽기·찾기 isolate)와 번갈아 기다린다.
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  String info(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('hex-info'))).data!;

  Future<void> open(WidgetTester tester, String path) async {
    await pump(tester);
    await tester.runAsync(() => ws.open(path));
    await tester.pump();
    await waitFor(tester, () => find.text('4D').evaluate().isNotEmpty || find.text('00').evaluate().isNotEmpty);
  }

  testWidgets('a binary file opens as Hex: offset, bytes and characters; arrows move the selection', (tester) async {
    final f = File('${root.path}/a.exe')..writeAsBytesSync([0x4D, 0x5A, 0x90, 0x00, ...List.filled(40, 0x41)]);
    await open(tester, f.path);
    expect(ws.active!.hex, isTrue);
    expect(find.byType(HexView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
    expect(find.text('00000000'), findsOneWidget);
    expect(find.text('00000010'), findsOneWidget);
    expect(find.text('4D'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(info(tester), contains('0x00000000'));
    expect(info(tester), contains('0x4D · 77'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(info(tester), contains('0x00000001'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(info(tester), contains('0x00000011'));
    await tester.tap(find.text('90'));
    await tester.pump();
    expect(info(tester), contains('0x00000002'));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('go to an offset and find bytes or text (wrapping round)', (tester) async {
    final bytes = List.filled(4096, 0)..setAll(3000, 'NEEDLE'.codeUnits);
    final f = File('${root.path}/b.bin')..writeAsBytesSync(bytes);
    await open(tester, f.path);

    await tester.enterText(find.byKey(const ValueKey('hex-goto')), '0x100');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(info(tester), contains('0x00000100 (256)'));

    await tester.enterText(find.byKey(const ValueKey('hex-find')), '4E 45 45');
    await tester.tap(find.byKey(const ValueKey('hex-find-next')));
    await waitFor(tester, () => info(tester).contains('(3,000)'));
    expect(info(tester), contains('0x00000BB8 (3,000)'));
    expect(info(tester), contains('3바이트'));

    await tester.tap(find.text('글'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('hex-find')), 'NEEDLE');
    await tester.tap(find.byKey(const ValueKey('hex-find-next')));
    await waitFor(tester, () => find.text('찾는 중…').evaluate().isEmpty);
    expect(info(tester), contains('(3,000)'), reason: 'from just after the selection it wraps round to the same match');

    await tester.enterText(find.byKey(const ValueKey('hex-goto')), '99999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('파일 안의 오프셋이 아닙니다.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a 1 GB file opens at once and jumps to its end without being read whole', (tester) async {
    final f = File('${root.path}/big.bin');
    final raf = f.openSync(mode: FileMode.write)
      ..writeFromSync([0x00, 0x01])
      ..setPositionSync(1024 * 1024 * 1024 - 2)
      ..writeFromSync([0xCA, 0xFE]);
    raf.closeSync(); // 듬성한(sparse) 파일이라 디스크는 거의 쓰지 않는다.
    final watch = Stopwatch()..start();
    await open(tester, f.path);
    expect(ws.active!.hex, isTrue);
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    await tester.enterText(find.byKey(const ValueKey('hex-goto')), '0x3FFFFFFE');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitFor(tester, () => find.text('CA').evaluate().isNotEmpty);
    expect(find.text('CA'), findsOneWidget);
    expect(find.text('3FFFFFF0'), findsOneWidget);
    expect(info(tester), contains('1.00 GB'));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a text file can be viewed as Hex and back', (tester) async {
    final f = File('${root.path}/t.txt')..writeAsStringSync('MZ text');
    await pump(tester);
    await tester.runAsync(() => ws.open(f.path));
    await tester.pump();
    expect(ws.active!.hex, isFalse);
    expect(hub.value!.commands[CommandIds.openAsText].enabled, isFalse);
    await tester.runAsync(() async => hub.value!.commands[CommandIds.openAsHex].run());
    await waitFor(tester, () => find.text('4D').evaluate().isNotEmpty);
    expect(ws.active!.hex, isTrue);
    expect(ws.documents, hasLength(1), reason: 'the same tab');
    await tester.runAsync(() async {
      hub.value!.commands[CommandIds.openAsText].run();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(ws.active!.hex, isFalse);
    expect(ws.active!.controller.text, 'MZ text');
    await tester.pump(const Duration(milliseconds: 600));
  });
}
