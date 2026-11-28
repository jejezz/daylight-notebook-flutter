import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  late Directory root;
  late Workspace ws;
  String? openPath;
  String? savePath;
  String? clipboard;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('dn_screen_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    openPath = savePath = clipboard = null;
  });
  tearDown(() {
    ws.dispose();
    root.deleteSync(recursive: true);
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
          pickSave: (_) async => savePath,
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
    expect(find.text('파일을 열거나 새 문서를 만드세요'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '열기'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '새 파일'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '클립보드에서 가져오기'), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
  });

  testWidgets('new file opens an empty untitled tab', (tester) async {
    await pump(tester);
    await tester.tap(find.text('새 파일'));
    await settle(tester);
    expect(find.text('새 문서 1'), findsOneWidget);
    expect(find.byType(CodeEditor), findsOneWidget);
  });

  testWidgets('import from clipboard opens an unsaved tab with the text', (tester) async {
    clipboard = 'from\r\nclipboard';
    await pump(tester);
    await tester.tap(find.text('클립보드에서 가져오기'));
    await settle(tester);
    expect(find.text('● 새 문서 1'), findsOneWidget);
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
    expect(find.text('note.txt'), findsOneWidget);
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
    for (var i = 0; i < 50 && !ws.isEmpty; i++) {
      await settle(tester);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    await settle(tester);
    expect(ws.isEmpty, isTrue);
    expect(File(savePath!).readAsStringSync(), 'saved text');
  });
}
