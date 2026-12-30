import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

/// 탭의 제목. 같은 이름이 앱 바에도 보이므로(title-bar.md §3) 그것은 뺀다.
Finder tabTitle(String title) => find.byWidgetPredicate(
  (w) => w is Text && w.data == title && w.key != const ValueKey('app-bar-file'),
);

void main() {
  late Directory root;
  late Workspace ws;
  String? openPath;
  String? savePath;
  String? clipboard;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('dn_screen_');
    ws = Workspace(
      copies: SaveCopies(Directory('${root.path}/copies')),
      recent: RecentFiles(File('${root.path}/recent.json')),
      windows: false,
    );
    openPath = savePath = clipboard = null;
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(
          workspace: ws,
          onAbout: () {},
          pickOpen: () async => openPath,
          pickSave: (_, _) async => switch (savePath) {
            final path? => FileSaveLocation(path),
            null => null,
          },
          readClipboard: () async => clipboard,
        ),
      ),
    );
  }

  // 편집기에 포커스가 있으면 커서 깜빡임 때문에 pumpAndSettle 이 끝나지 않는다.
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 100));

  testWidgets('start screen offers open, new file and import from clipboard; open is the primary action', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('파일을 여기에 끌어다 놓으세요'), findsOneWidget);
    expect(find.byKey(const ValueKey('drop-zone')), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '열기'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '새 파일'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '클립보드에서 가져오기'), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
  });

  testWidgets('new file opens an empty untitled tab', (tester) async {
    await pump(tester);
    await tester.tap(find.text('새 파일'));
    await settle(tester);
    expect(tabTitle('새 문서 1'), findsOneWidget);
    expect(find.byType(CodeEditor), findsOneWidget);
  });

  testWidgets('import from clipboard opens an unsaved tab with the text', (tester) async {
    clipboard = 'from\r\nclipboard';
    await pump(tester);
    await tester.tap(find.text('클립보드에서 가져오기'));
    await settle(tester);
    expect(tabTitle('● 새 문서 1'), findsOneWidget);
    expect(ws.active!.controller.text, 'from\nclipboard');
  });

  testWidgets('empty clipboard shows a notice and stays on the start screen', (tester) async {
    clipboard = '';
    await pump(tester);
    await tester.tap(find.text('클립보드에서 가져오기'));
    await settle(tester);
    expect(find.text('클립보드에 글이 없습니다'), findsOneWidget);
    expect(ws.isEmpty, isTrue);
  });

  testWidgets('open shows the file in a tab', (tester) async {
    final file = File('${root.path}/note.txt')..writeAsStringSync('hello\n');
    openPath = file.path;
    await pump(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('열기'));
      // 파일 읽기가 끝날 때까지 실제 시간으로 기다린다.
      for (var i = 0; i < 50 && ws.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await settle(tester);
    expect(tabTitle('note.txt'), findsOneWidget);
    expect(ws.active!.controller.text, 'hello\n');
  });

  testWidgets('a missing file reports an error with a copy action', (tester) async {
    openPath = '${root.path}/missing.txt';
    await pump(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('열기'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);
    expect(find.textContaining('열지 못했습니다'), findsOneWidget);
    expect(find.text('복사'), findsOneWidget);
  });

  testWidgets('closing an unsaved tab asks first; cancel keeps it, discard closes it', (tester) async {
    clipboard = 'keep me';
    await pump(tester);
    await tester.tap(find.text('클립보드에서 가져오기'));
    await settle(tester);

    await tester.tap(find.byTooltip('탭 닫기'));
    await settle(tester);
    expect(find.text('저장하지 않은 변경'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await settle(tester);
    expect(ws.documents, hasLength(1));

    await tester.tap(find.byTooltip('탭 닫기'));
    await settle(tester);
    await tester.tap(find.text('저장 안 함'));
    await settle(tester);
    expect(ws.isEmpty, isTrue);
    expect(find.text('열기'), findsOneWidget);
  });

  testWidgets('saving from the close prompt writes the file', (tester) async {
    clipboard = 'saved text';
    savePath = '${root.path}/out.txt';
    await pump(tester);
    await tester.tap(find.text('클립보드에서 가져오기'));
    await settle(tester);
    await tester.tap(find.byTooltip('탭 닫기'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    // 대화상자가 닫히는 프레임을 그린 뒤, 실제 파일 쓰기는 실제 시간으로 기다린다.
    // 최근 파일 목록 쓰기까지 끝나야 임시 폴더를 지울 수 있다.
    final recent = File('${root.path}/recent.json');
    for (var i = 0; i < 100 && (!ws.isEmpty || !recent.existsSync()); i++) {
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    await settle(tester);
    expect(ws.isEmpty, isTrue);
    expect(File(savePath!).readAsStringSync(), 'saved text');
  });

  group('drop', () {
    DropTarget target(WidgetTester tester) => tester.widget<DropTarget>(find.byType(DropTarget));

    testWidgets('dragging over the window highlights it, leaving clears it', (tester) async {
      await pump(tester);
      target(tester).onDragEntered!(DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero));
      await settle(tester);
      expect(find.text('놓으면 엽니다'), findsOneWidget);
      target(tester).onDragExited!(DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero));
      await settle(tester);
      expect(find.text('놓으면 엽니다'), findsNothing);
    });

    testWidgets('dropped files open in tabs; a dropped folder opens in the sidebar', (tester) async {
      final a = File('${root.path}/a.txt')..writeAsStringSync('A');
      final b = File('${root.path}/b.md')..writeAsStringSync('B');
      final folder = Directory('${root.path}/folder')..createSync();
      await pump(tester);
      target(tester).onDragEntered!(DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero));
      await settle(tester);
      await tester.runAsync(() async {
        target(tester).onDragDone!(
          DropDoneDetails(
            files: [DropItemFile(a.path), DropItemFile(folder.path), DropItemFile(b.path)],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        for (var i = 0; i < 50 && ws.documents.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await settle(tester);
      expect([for (final d in ws.documents) d.fileName], ['a.txt', 'b.md']);
      expect(find.text('놓으면 엽니다'), findsNothing);
      expect(ws.sidebar.folder, folder.path);
      expect(ws.sidebar.visible, isTrue);
      expect(find.byKey(const ValueKey('folder-sidebar')), findsOneWidget);
    });

    testWidgets('dropping onto an open editor adds a tab', (tester) async {
      final a = File('${root.path}/c.txt')..writeAsStringSync('C');
      await pump(tester);
      await tester.tap(find.text('새 파일'));
      await settle(tester);
      ws.active!.controller.text = 'keep';
      await tester.runAsync(() async {
        target(tester).onDragDone!(
          DropDoneDetails(files: [DropItemFile(a.path)], localPosition: Offset.zero, globalPosition: Offset.zero),
        );
        for (var i = 0; i < 50 && ws.documents.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await settle(tester);
      expect(ws.documents, hasLength(2));
      expect(ws.active!.fileName, 'c.txt');
    });
  });

  group('recent files', () {
    testWidgets('no list when nothing was opened yet', (tester) async {
      await pump(tester);
      expect(find.byKey(const ValueKey('recent-files')), findsNothing);
    });

    testWidgets('shows recent files; X removes one from the list without touching the file', (tester) async {
      final a = File('${root.path}/alpha.txt')..writeAsStringSync('A');
      final b = File('${root.path}/beta.txt')..writeAsStringSync('B');
      await tester.runAsync(() async {
        await ws.recent!.add(a.path);
        await ws.recent!.add(b.path);
      });
      await pump(tester);
      expect(find.text('최근 파일'), findsOneWidget);
      expect(find.text('alpha.txt'), findsOneWidget);
      expect(find.text('beta.txt'), findsOneWidget);
      expect(find.text(root.path), findsNWidgets(2));

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('목록에서 빼기').first); // 맨 위 = beta (최근)
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await settle(tester);
      expect(find.text('beta.txt'), findsNothing);
      expect(find.text('alpha.txt'), findsOneWidget);
      expect(b.existsSync(), isTrue);
      expect(ws.recent!.paths, [a.path]);
    });

    testWidgets('tapping a recent file opens it', (tester) async {
      final a = File('${root.path}/gamma.txt')..writeAsStringSync('G');
      await tester.runAsync(() => ws.recent!.add(a.path));
      await pump(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('gamma.txt'));
        for (var i = 0; i < 50 && ws.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await settle(tester);
      expect(ws.active!.fileName, 'gamma.txt');
    });

    testWidgets('opening a file adds it to the list', (tester) async {
      final a = File('${root.path}/delta.txt')..writeAsStringSync('D');
      openPath = a.path;
      await pump(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('열기'));
        for (var i = 0; i < 50 && ws.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      expect(ws.recent!.paths, [a.path]);
    });

    testWidgets('with a document open, the open button lists recent files: X removes, tapping opens', (tester) async {
      final a = File('${root.path}/alpha.txt')..writeAsStringSync('A');
      final b = File('${root.path}/beta.txt')..writeAsStringSync('B');
      await tester.runAsync(() async {
        await ws.recent!.add(a.path);
        await ws.recent!.add(b.path);
      });
      await pump(tester);
      expect(find.byKey(const ValueKey('open-button')), findsNothing); // 시작 화면에는 목록이 이미 있다
      ws.newFile();
      ws.active!.controller.text = 'keep';
      await settle(tester);
      expect(find.text('alpha.txt'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('open-button')));
      await settle(tester);
      expect(find.text('alpha.txt'), findsOneWidget);
      expect(find.text('beta.txt'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('목록에서 빼기').first); // 맨 위 = beta (최근)
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await settle(tester);
      expect(find.text('beta.txt'), findsNothing);
      expect(find.text('alpha.txt'), findsOneWidget); // 메뉴는 열린 채로
      expect(ws.documents, hasLength(1));

      await tester.runAsync(() async {
        await tester.tap(find.text('alpha.txt'));
        for (var i = 0; i < 50 && ws.documents.length < 2; i++) {
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await settle(tester);
      expect(ws.documents, hasLength(2));
      expect(ws.active!.fileName, 'alpha.txt');
      expect(ws.active!.focusNode.hasFocus, isTrue);
      // 시험 환경(Android 로 친다)에서 편집기 커서 깜빡임이 100 ms 타이머를 건다.
      await tester.pump(const Duration(milliseconds: 200));
    });

    testWidgets('the open button menu has a divider and "choose file", which shows the file dialog', (tester) async {
      final a = File('${root.path}/alpha.txt')..writeAsStringSync('A');
      final b = File('${root.path}/beta.txt')..writeAsStringSync('B');
      await tester.runAsync(() => ws.recent!.add(a.path));
      openPath = b.path;
      await pump(tester);
      ws.newFile();
      ws.active!.controller.text = 'keep';
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('open-button')));
      await settle(tester);
      expect(ws.documents, hasLength(1)); // 아직 파일 고르는 창을 열지 않았다
      final divider = tester.getCenter(find.byKey(const ValueKey('open-menu-divider'))).dy;
      expect(tester.getCenter(find.text('alpha.txt')).dy, lessThan(divider));
      expect(tester.getCenter(find.text('파일 고르기')).dy, greaterThan(divider));

      await tester.runAsync(() async {
        await tester.tap(find.text('파일 고르기'));
        for (var i = 0; i < 50 && ws.documents.length < 2; i++) {
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      expect(ws.active!.fileName, 'beta.txt');
    });

    testWidgets('without recent files the open button shows the file dialog right away', (tester) async {
      final a = File('${root.path}/alpha.txt')..writeAsStringSync('A');
      openPath = a.path;
      await pump(tester);
      ws.newFile();
      ws.active!.controller.text = 'keep';
      await settle(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('open-button')));
        for (var i = 0; i < 50 && ws.documents.length < 2; i++) {
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('파일 고르기'), findsNothing);
      expect(ws.active!.fileName, 'alpha.txt');
    });
  });
}
