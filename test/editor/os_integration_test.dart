import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/open_requests.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

const channel = MethodChannel(OpenRequests.channelName);

/// 네이티브 쪽이 'open' 을 보낸 것처럼 한다.
Future<void> nativeOpens(List<String> paths) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      OpenRequests.channelName,
      const StandardMethodCodec().encodeMethodCall(MethodCall('open', paths)),
      (_) {},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var readyCalls = 0;

  setUp(() {
    readyCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'ready') readyCalls++;
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  group('open requests', () {
    test('launch arguments: paths only, flags dropped', () {
      expect(OpenRequests.pathsFromArgs(['--debug', '/a.txt', '', r'C:\b c.txt']), ['/a.txt', r'C:\b c.txt']);
    });

    test('requests before the screen attaches wait, later ones go straight through', () async {
      final requests = OpenRequests();
      await requests.start(['/first.txt']);
      expect(readyCalls, 1);
      await nativeOpens(['/from-finder.md']);
      final got = <List<String>>[];
      requests.attach(got.add);
      expect(got, [
        ['/first.txt', '/from-finder.md'],
      ]);
      await nativeOpens(['/later.txt']);
      expect(got.last, ['/later.txt']);
      requests.detach();
      await nativeOpens(['/queued.txt']);
      expect(got, hasLength(2));
    });

    test('works without a native side (Linux, tests)', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      final requests = OpenRequests();
      await requests.start(['/x.txt']);
      final got = <List<String>>[];
      requests.attach(got.add);
      expect(got.single, ['/x.txt']);
    });
  });

  group('screen', () {
    late Directory root;
    late Workspace ws;
    setUp(() {
      root = Directory.systemTemp.createTempSync('dn_os_');
      ws = Workspace(
        copies: SaveCopies(Directory('${root.path}/copies')),
        recent: RecentFiles(File('${root.path}/recent.json')),
        windows: false,
      );
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    testWidgets('a file sent by the OS opens in a tab and brings the window to the front', (tester) async {
      final file = File('${root.path}/finder.txt')..writeAsStringSync('from finder');
      final requests = OpenRequests();
      var fronted = 0;
      await tester.runAsync(() => requests.start(const []));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(
            workspace: ws,
            onAbout: () {},
            openRequests: requests,
            bringToFront: () async => fronted++,
          ),
        ),
      );
      await tester.runAsync(() async {
        await nativeOpens([file.path, root.path]);
        for (var i = 0; i < 50 && fronted == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await settle(tester);
      expect(ws.active!.fileName, 'finder.txt');
      expect(fronted, 1);
      // 폴더는 사이드바에 열린다 (F-09).
      expect(ws.sidebar.folder, root.path);
    });

    testWidgets('file:line:column on the command line opens the file with the cursor there (O-04)', (tester) async {
      final file = File('${root.path}/cli.txt')..writeAsStringSync('one\ntwo\nthree words\n');
      final requests = OpenRequests();
      await tester.runAsync(() => requests.start(['--debug', '${file.path}:3:7']));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}, openRequests: requests),
        ),
      );
      // 화면이 붙을 때(initState) 받은 요청이라 시험의 가짜 시간 안에서 돈다: 진짜 파일 읽기와 번갈아 기다린다.
      for (var i = 0; i < 50 && ws.documents.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await settle(tester);
      expect(ws.active!.fileName, 'cli.txt');
      final s = ws.active!.controller.selection;
      expect((s.extentIndex, s.extentOffset), (2, 6));
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('the menu hub follows the open document', (tester) async {
      final hub = EditorMenuHub();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}, menuHub: hub),
        ),
      );
      await settle(tester);
      expect(hub.value, isNotNull);
      expect(hub.value!.commands[CommandIds.save].enabled, isFalse, reason: 'no document yet');
      ws.newFile();
      await settle(tester);
      expect(hub.value!.commands[CommandIds.save].enabled, isTrue);
      expect(hub.value!.commands[CommandIds.find].enabled, isTrue);
      hub.dispose();
    });
  });
}
