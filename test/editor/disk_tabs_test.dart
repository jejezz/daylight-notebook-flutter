import 'dart:convert';
import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

/// 다른 프로그램이 파일을 바꾼 것처럼: 내용을 쓰고 수정 시각을 확실히 옮긴다.
void changeOnDisk(String path, String text, {int minutes = 1}) => File(path)
  ..writeAsStringSync(text)
  ..setLastModifiedSync(DateTime.now().add(Duration(minutes: minutes)));

void main() {
  late Directory root;
  late Workspace ws;
  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_disk_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  String p(String name) => '${root.path}/$name';

  group('external changes (F-06)', () {
    test('an untouched tab quietly reloads; a touched file with the same text stays as it is', () async {
      File(p('a.txt')).writeAsStringSync('one\n');
      final doc = await ws.open(p('a.txt'));
      final lines = doc.controller.codeLines;

      File(p('a.txt')).setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      await ws.checkDisk();
      expect(identical(doc.controller.codeLines, lines), isTrue, reason: 'same text: nothing reloaded');
      expect(doc.external, ExternalChange.none);

      changeOnDisk(p('a.txt'), 'two\n', minutes: 2);
      await ws.checkDisk();
      expect(doc.controller.text, 'two\n');
      expect(doc.dirty, isFalse);
      expect(doc.external, ExternalChange.none);
      doc.controller.undo();
      expect(doc.controller.text, 'one\n', reason: 'a reload can be undone');
    });

    test('a tab with edits is only marked; keep mine or reload from disk', () async {
      File(p('b.txt')).writeAsStringSync('disk v1\n');
      final doc = await ws.open(p('b.txt'));
      doc.controller.text = 'my edit\n';
      changeOnDisk(p('b.txt'), 'disk v2\n');
      await ws.checkDisk();
      expect(doc.external, ExternalChange.modified);
      expect(doc.controller.text, 'my edit\n');

      doc.keepMine();
      expect(doc.external, ExternalChange.none);
      await ws.checkDisk();
      expect(doc.external, ExternalChange.none, reason: 'kept: the same disk change is not reported again');

      changeOnDisk(p('b.txt'), 'disk v3\n', minutes: 3);
      await ws.checkDisk();
      expect(doc.external, ExternalChange.modified);
      await ws.reloadFromDisk(doc);
      expect((doc.controller.text, doc.dirty, doc.external), ('disk v3\n', false, ExternalChange.none));
    });

    test('a deleted file keeps its text and counts as modified; it clears when the file comes back', () async {
      File(p('c.txt')).writeAsStringSync('keep\n');
      final doc = await ws.open(p('c.txt'));
      File(p('c.txt')).deleteSync();
      await ws.checkDisk();
      expect((doc.external, doc.dirty, doc.controller.text), (ExternalChange.deleted, true, 'keep\n'));

      File(p('c.txt')).writeAsStringSync('keep\n');
      await ws.checkDisk();
      expect((doc.external, doc.dirty), (ExternalChange.none, false));
    });

    test('saving updates the disk stamp, so our own save is not an external change', () async {
      File(p('d.txt')).writeAsStringSync('x');
      final doc = await ws.open(p('d.txt'));
      doc.controller.text = 'y';
      await ws.save(doc);
      await ws.checkDisk();
      expect((doc.external, doc.dirty), (ExternalChange.none, false));
    });
  });

  group('tabs (F-02)', () {
    test('move keeps the active tab', () {
      final a = ws.newFile(), b = ws.newFile(), c = ws.newFile();
      ws.activate(0);
      ws.move(0, 2);
      expect(ws.documents, [b, c, a]);
      expect(ws.active, a);
      ws.move(2, 0);
      expect(ws.documents, [a, b, c]);
    });

    test('reopen closed file tabs, newest first, skipping files that are gone', () async {
      File(p('1.txt')).writeAsStringSync('1');
      File(p('2.txt')).writeAsStringSync('2');
      ws.close(await ws.open(p('1.txt')));
      ws.close(await ws.open(p('2.txt')));
      ws.close(ws.newFile()); // 이름 없는 문서는 되살릴 것이 없다
      expect(ws.canReopenClosed, isTrue);
      File(p('2.txt')).deleteSync();
      final doc = await ws.reopenClosed();
      expect(doc!.fileName, '1.txt');
      expect(await ws.reopenClosed(), isNull);
      expect(ws.canReopenClosed, isFalse);
    });

    test('an interrupted save copy opens as an unsaved untitled document', () async {
      final dir = Directory(p('copies'))..createSync();
      File('${dir.path}/9-x').writeAsStringSync('original text\n');
      File('${dir.path}/9-x.json').writeAsStringSync(jsonEncode({'path': p('lost.txt'), 'startedAt': '2026-11-29T10:00:00.000'}));
      final copy = (await ws.copies.pending()).single;
      final doc = await ws.openSaveCopy(copy);
      expect((doc.isUntitled, doc.dirty, doc.controller.text), (true, true, 'original text\n'));
    });
  });

  group('screen', () {
    Future<void> pump(WidgetTester tester, {List<PendingSaveCopy> copies = const []}) => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, diskCheckInterval: null, pendingSaveCopies: copies),
      ),
    );
    Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

    testWidgets('the change bar offers reload / keep mine; saving over a change asks first', (tester) async {
      File(p('e.txt')).writeAsStringSync('disk\n');
      late EditorDocument doc;
      await tester.runAsync(() async => doc = await ws.open(p('e.txt')));
      await pump(tester);
      doc.controller.text = 'mine\n';
      await tester.runAsync(() async {
        changeOnDisk(p('e.txt'), 'theirs\n');
        await ws.checkDisk();
      });
      await settle(tester);
      expect(find.byKey(const ValueKey('external-bar')), findsOneWidget);
      expect(find.text('디스크 내용으로 다시 읽기'), findsOneWidget);

      // 저장하면 덮어쓸지 묻는다. 취소하면 파일은 그대로다.
      await tester.tap(find.byKey(const ValueKey('save-button')));
      await settle(tester);
      expect(find.text('디스크의 파일이 바뀌었습니다'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await settle(tester);
      await settle(tester);
      expect(File(p('e.txt')).readAsStringSync(), 'theirs\n');

      await tester.tap(find.text('내 것 유지'));
      await settle(tester);
      expect(find.byKey(const ValueKey('external-bar')), findsNothing);
    });

    testWidgets('an interrupted save is offered at startup and can be opened in a new tab', (tester) async {
      final dir = Directory(p('copies'))..createSync();
      File('${dir.path}/7-y').writeAsStringSync('before save\n');
      File('${dir.path}/7-y.json').writeAsStringSync(jsonEncode({'path': p('doc.txt'), 'startedAt': '2026-11-29T10:00:00.000'}));
      late List<PendingSaveCopy> copies;
      await tester.runAsync(() async => copies = await ws.copies.pending());
      await pump(tester, copies: copies);
      await settle(tester);
      expect(find.text('저장이 끝나지 않은 파일'), findsOneWidget);
      await tester.tap(find.text('원본을 새 탭으로 열기'));
      // 대화상자가 닫히는 프레임을 그린 뒤 실제 파일 읽기를 기다린다.
      for (var i = 0; i < 50 && ws.isEmpty; i++) {
        await settle(tester);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(tester);
      expect(ws.active!.controller.text, 'before save\n');
      await tester.runAsync(() async => expect(await ws.copies.pending(), isEmpty));
    });
  });
}
