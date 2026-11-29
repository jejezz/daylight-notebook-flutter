import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/open_requests.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/l10n/app_localizations_ko.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const channel = MethodChannel(OpenRequests.channelName);

/// 네이티브 쪽이 'open' 을 보낸 것처럼 한다.
Future<void> nativeOpens(List<String> paths) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .handlePlatformMessage(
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
    tearDown(() {
      ws.dispose();
      root.deleteSync(recursive: true);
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
      expect(find.text('폴더는 아직 열 수 없습니다. 파일만 열었습니다.'), findsOneWidget);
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
      expect(hub.value!.save, isNull, reason: 'no document yet');
      ws.newFile();
      await settle(tester);
      expect(hub.value!.save, isNotNull);
      expect(hub.value!.find, isNotNull);
      hub.dispose();
    });
  });

  group('menus', () {
    final l10n = AppLocalizationsKo();
    EditorMenuActions actions({bool doc = false, List<String> recent = const []}) => EditorMenuActions(
      newFile: () {},
      open: () {},
      fromClipboard: () {},
      recent: recent,
      openRecent: (_) {},
      save: doc ? () {} : null,
      find: doc ? () {} : null,
      zoomIn: () {},
      zoomOut: () {},
      zoomReset: () {},
    );

    PlatformMenuItem itemNamed(List<PlatformMenu> menus, String label) {
      PlatformMenuItem? walk(List<PlatformMenuItem> items) {
        for (final i in items) {
          if (i.label == label) return i;
          if (i is PlatformMenu) {
            final found = walk(i.menus);
            if (found != null) return found;
          }
          if (i is PlatformMenuItemGroup) {
            final found = walk(i.members);
            if (found != null) return found;
          }
        }
        return null;
      }

      return walk(menus)!;
    }

    test('file, edit and view menus; document actions are disabled without a document', () {
      final menus = buildEditorMenus(l10n, actions());
      expect([for (final m in menus) m.label], ['파일', '편집', '보기']);
      expect(itemNamed(menus, '저장').onSelected, isNull);
      expect(itemNamed(menus, '저장').shortcut, isNull);
      expect(itemNamed(menus, '새 파일').onSelected, isNotNull);
      expect(itemNamed(menus, '최근 파일 없음'), isNotNull);
    });

    test('with a document, save has its shortcut; recent files are listed by name and folder', () {
      final menus = buildEditorMenus(l10n, actions(doc: true, recent: ['/Users/me/notes/todo.md']));
      expect(itemNamed(menus, '저장').shortcut, isNotNull);
      expect(itemNamed(menus, 'todo.md — notes'), isNotNull);
    });
  });
}
