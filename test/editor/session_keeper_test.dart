import 'dart:convert';
import 'dart:io';

import 'package:daylight_notebook/core/text/indent.dart';
import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

/// 앱 한 번 실행에 해당한다. 같은 폴더로 다시 만들면 "다음 실행"이다.
class Run {
  Run(this.root)
    : workspace = Workspace(
        copies: SaveCopies(Directory('${root.path}/copies')),
        recent: RecentFiles(File('${root.path}/recent.json')),
        windows: false,
      ) {
    keeper = SessionKeeper(
      workspace: workspace,
      sessions: SessionStore(File('${root.path}/session.json')),
      backups: BackupStore(Directory('${root.path}/backups')),
      backupDelay: const Duration(milliseconds: 10),
      sessionDelay: const Duration(milliseconds: 10),
    );
  }

  final Directory root;
  final Workspace workspace;
  late final SessionKeeper keeper;

  Future<List<StoredBackup>> backups() => keeper.backups.list();

  /// 강제 종료: flush 없이 버린다.
  void kill() {
    keeper.dispose();
    workspace.dispose();
  }

  Future<void> quit() async {
    await keeper.flush();
    kill();
  }
}

Future<void> until(Future<bool> Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!await done()) {
    if (DateTime.now().isAfter(deadline)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_keeper_'));
  tearDown(() => deleteTempDir(root));

  String p(String name) => '${root.path}/$name';

  test('first run with nothing stored is empty', () async {
    final run = Run(root);
    final report = await run.keeper.restore();
    expect(run.workspace.isEmpty, isTrue);
    expect(report.worthTelling, isFalse);
    run.kill();
  });

  test('unsaved untitled text survives a quit and comes back with its number and cursor', () async {
    final a = Run(root);
    await a.keeper.restore();
    a.workspace.newFile();
    final doc = a.workspace.newFile();
    doc.controller.text = 'line one\nline two';
    doc.controller.selection = const CodeLineSelection.collapsed(index: 1, offset: 4);
    await a.quit();

    final b = Run(root);
    final report = await b.keeper.restore();
    expect(report.unsaved, 1);
    final restored = b.workspace.documents.single;
    expect(restored.untitledNumber, 2);
    expect(restored.dirty, isTrue);
    expect(restored.controller.text, 'line one\nline two');
    expect(restored.controller.selection.extentIndex, 1);
    expect(restored.controller.selection.extentOffset, 4);
    expect(restored.restoreTopLine, 0, reason: 'never drawn, so the top line is still the first');
    expect(b.workspace.newFile().untitledNumber, 3);
    b.kill();
  });

  test('typing is backed up without a quit, so a crash keeps it', () async {
    final a = Run(root);
    await a.keeper.restore();
    a.workspace.newFile().controller.text = 'typed before crash';
    await until(() async => (await a.backups()).isNotEmpty);
    a.kill(); // 세션 파일 없이 꺼질 수도 있다.

    final b = Run(root);
    final report = await b.keeper.restore();
    expect(report.unsaved, 1);
    expect(b.workspace.documents.single.controller.text, 'typed before crash');
    b.kill();
  });

  test('saved files reopen from disk in order with the active tab, clean, keeping their format', () async {
    File(p('one.txt')).writeAsBytesSync(cp949Encode('가나다\r\n라마\r\n').bytes!);
    File(p('two.txt')).writeAsStringSync('two\n');
    final a = Run(root);
    await a.keeper.restore();
    final one = await a.workspace.open(p('one.txt'));
    one.controller.selection = const CodeLineSelection.collapsed(index: 1, offset: 2);
    await a.workspace.open(p('two.txt'));
    a.workspace.activate(0);
    await a.quit();

    final b = Run(root);
    await b.keeper.restore();
    final docs = b.workspace.documents;
    expect([for (final d in docs) d.fileName], ['one.txt', 'two.txt']);
    expect(b.workspace.active, same(docs[0]));
    expect(docs[0].dirty, isFalse);
    expect(docs[0].format, const TextFormat(encoding: TextEncoding.cp949, lineEnding: LineEnding.crlf));
    expect((docs[0].controller.selection.extentIndex, docs[0].controller.selection.extentOffset), (1, 2));
    expect(await b.backups(), isEmpty);
    b.kill();
  });

  test('the top visible line comes back, also for a tab that was never shown', () async {
    File(p('long.txt')).writeAsStringSync(List.generate(500, (i) => 'line $i').join('\n'));
    File(p('other.txt')).writeAsStringSync('x');
    final a = Run(root);
    await a.keeper.restore();
    (await a.workspace.open(p('long.txt'))).restoreTopLine = 120; // 편집기가 그 줄을 보이는 중인 것과 같다
    await a.workspace.open(p('other.txt'));
    await a.quit();
    expect(File(p('session.json')).readAsStringSync(), contains('"top":120'));

    // 다음 실행: long.txt 탭은 한 번도 그려지지 않고 다시 종료된다.
    final b = Run(root);
    await b.keeper.restore();
    expect(b.workspace.documents.first.restoreTopLine, 120);
    expect(
      b.workspace.documents.first.revealCursor,
      isFalse,
      reason: 'the scroll position wins over centring the cursor',
    );
    await b.quit();

    final c = Run(root);
    await c.keeper.restore();
    expect(c.workspace.documents.first.restoreTopLine, 120);
    c.kill();
  });

  test('folded sections come back; ones not applied yet are kept for the next quit', () async {
    File(p('f.py')).writeAsStringSync('def a():\n    x = 1\n    y = 2\n\ndef b():\n    pass\n');
    final a = Run(root);
    await a.keeper.restore();
    final doc = await a.workspace.open(p('f.py'));
    doc.controller.collapseChunk(4, 6); // def b 를 접었다
    await a.quit();
    expect(File(p('session.json')).readAsStringSync(), contains('"folds":[4]'));

    final b = Run(root);
    await b.keeper.restore();
    final restored = b.workspace.documents.single;
    expect(restored.restoreFolds, [4]);
    expect(restored.dirty, isFalse);
    await b.quit(); // 한 번도 그리지 않음

    final c = Run(root);
    await c.keeper.restore();
    expect(c.workspace.documents.single.restoreFolds, [4]);
    c.kill();
  });

  test('bookmarks come back after a quit', () async {
    File(p('b.txt')).writeAsStringSync('one\ntwo\nthree\n');
    final a = Run(root);
    await a.keeper.restore();
    (await a.workspace.open(p('b.txt'))).toggleBookmark(2);
    await a.quit();
    expect(File(p('session.json')).readAsStringSync(), contains('"bookmarks":[2]'));
    final b = Run(root);
    await b.keeper.restore();
    expect(b.workspace.documents.single.bookmarks, [2]);
    b.kill();
  });

  test('a session without a top line centres the cursor as before; a top line past the end is clamped', () async {
    File(p('s.txt')).writeAsStringSync('a\nb\nc');
    File(p('session.json')).writeAsStringSync(
      '{"version":1,"active":0,"tabs":[{"id":"x","path":${jsonEncode(p('s.txt'))},"line":2,"column":0}]}',
    );
    final a = Run(root);
    await a.keeper.restore();
    expect(a.workspace.documents.single.restoreTopLine, isNull);
    expect(a.workspace.documents.single.revealCursor, isTrue);
    a.kill();

    File(p('session.json')).writeAsStringSync(
      '{"version":1,"active":0,"tabs":[{"id":"x","path":${jsonEncode(p('s.txt'))},"line":0,"column":0,"top":99}]}',
    );
    final b = Run(root);
    await b.keeper.restore();
    expect(b.workspace.documents.single.restoreTopLine, 2);
    b.kill();
  });

  test('a cursor past the end of a file that got shorter is clamped', () async {
    File(p('s.txt')).writeAsStringSync('aaaa\nbbbb\ncccc');
    final a = Run(root);
    await a.keeper.restore();
    (await a.workspace.open(p('s.txt'))).controller.selection = const CodeLineSelection.collapsed(index: 2, offset: 4);
    await a.quit();
    File(p('s.txt')).writeAsStringSync('x');

    final b = Run(root);
    await b.keeper.restore();
    final sel = b.workspace.documents.single.controller.selection;
    expect((sel.extentIndex, sel.extentOffset), (0, 1));
    b.kill();
  });

  test('saving and closing remove the backup', () async {
    final a = Run(root);
    await a.keeper.restore();
    final doc = a.workspace.newFile();
    doc.controller.text = 'save me';
    await until(() async => (await a.backups()).length == 1);
    await a.workspace.save(doc, path: p('saved.txt'));
    await until(() async => (await a.backups()).isEmpty);
    expect(a.workspace.recent!.paths, [p('saved.txt')]);

    final other = a.workspace.newFile();
    other.controller.text = 'discard me';
    await until(() async => (await a.backups()).length == 1);
    a.workspace.close(other);
    await until(() async => (await a.backups()).isEmpty);
    await a.quit();

    final b = Run(root);
    final report = await b.keeper.restore();
    expect(report.unsaved, 0);
    expect([for (final d in b.workspace.documents) d.fileName], ['saved.txt']);
    b.kill();
  });

  test('editing an opened file backs it up; if the file changed on disk meanwhile, it is reported', () async {
    File(p('f.txt')).writeAsStringSync('disk v1\n');
    final a = Run(root);
    await a.keeper.restore();
    final doc = await a.workspace.open(p('f.txt'));
    doc.controller.text = 'my edit\n';
    await a.quit();
    // 다른 프로그램이 바꿨다. 수정 시각이 확실히 달라지게 한다.
    File(p('f.txt'))
      ..writeAsStringSync('disk v2, longer\n')
      ..setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));

    final b = Run(root);
    final report = await b.keeper.restore();
    expect((report.unsaved, report.changedOnDisk), (1, 1));
    final restored = b.workspace.documents.single;
    expect(restored.path, p('f.txt'));
    expect(restored.controller.text, 'my edit\n');
    expect(restored.dirty, isTrue);
    b.kill();
  });

  test('a file that disappeared is reported and skipped', () async {
    File(p('gone.txt')).writeAsStringSync('x');
    final a = Run(root);
    await a.keeper.restore();
    await a.workspace.open(p('gone.txt'));
    await a.quit();
    File(p('gone.txt')).deleteSync();

    final b = Run(root);
    final report = await b.keeper.restore();
    expect(report.missing, 1);
    expect(b.workspace.isEmpty, isTrue);
    b.kill();
  });

  test('empty untitled tabs are not kept in the session', () async {
    final a = Run(root);
    await a.keeper.restore();
    a.workspace.newFile();
    expect(a.keeper.currentSession().tabs, isEmpty);
    a.kill();
  });

  test('clipboard import is backed up right away', () async {
    final a = Run(root);
    await a.keeper.restore();
    a.workspace.fromClipboard('pasted');
    await until(() async => (await a.backups()).length == 1);
    expect(await (await a.backups()).single.readText(), 'pasted');
    a.kill();
  });

  group('chosen language', () {
    test('a language picked for a saved file comes back after a quit', () async {
      File(p('notes.txt')).writeAsStringSync('select 1;\n');
      final a = Run(root);
      await a.keeper.restore();
      final doc = await a.workspace.open(p('notes.txt'));
      expect(doc.language.isPlain, isTrue);
      doc.chooseLanguage(FileLanguage.byId('sql')!);
      await a.quit();

      final b = Run(root);
      await b.keeper.restore();
      final restored = b.workspace.documents.single;
      expect(restored.language.id, 'sql');
      expect(restored.chosenLanguageId, 'sql');
      expect(restored.dirty, isFalse);
      b.kill();
    });

    test('an unsaved document keeps its language, even after a crash without a session', () async {
      final a = Run(root);
      await a.keeper.restore();
      final doc = a.workspace.newFile();
      doc.chooseLanguage(FileLanguage.byId('python')!);
      doc.controller.text = 'print(1)';
      await until(() async => (await a.backups()).length == 1);
      expect((await a.backups()).single.meta.language, 'python');
      a.kill(); // 세션 파일 없이 꺼짐

      final b = Run(root);
      await b.keeper.restore();
      expect(b.workspace.documents.single.language.id, 'python');
      b.kill();
    });

    test('a detected language is not stored, and an unknown id is ignored', () async {
      File(p('main.dart')).writeAsStringSync('void main() {}\n');
      final a = Run(root);
      await a.keeper.restore();
      await a.workspace.open(p('main.dart'));
      expect(a.keeper.currentSession().tabs.single.language, isNull);
      a.kill();

      File(p('session.json')).writeAsStringSync(
        '{"version":1,"active":0,"tabs":[{"id":"x","path":${jsonEncode(p('main.dart'))},"line":0,"column":0,"language":"klingon"}]}',
      );
      final b = Run(root);
      await b.keeper.restore();
      expect(b.workspace.documents.single.language.id, 'dart');
      expect(b.workspace.documents.single.chosenLanguageId, isNull);
      b.kill();
    });
  });

  test('a chosen indent comes back after a quit and with a reopened encoding; a detected one is read again', () async {
    File(p('tabs.py')).writeAsStringSync('if x:\n\tpass\n');
    File(p('plain.txt')).writeAsStringSync('a\n');
    final a = Run(root);
    await a.keeper.restore();
    await a.workspace.open(p('tabs.py'));
    final plain = await a.workspace.open(p('plain.txt'));
    plain.setIndent(const IndentStyle.spaces(2));
    final again = await a.workspace.reopen(plain, TextEncoding.utf8);
    expect(again.indent, const IndentStyle.spaces(2));
    final untitled = a.workspace.newFile()..setIndent(const IndentStyle.tabs());
    untitled.controller.text = 'x';
    await a.quit();

    final b = Run(root);
    await b.keeper.restore();
    final [tabs, restored, fresh] = b.workspace.documents;
    expect((tabs.indent, tabs.chosenIndent), (const IndentStyle.tabs(), null));
    expect((restored.indent, restored.chosenIndent), (const IndentStyle.spaces(2), 'space2'));
    expect(fresh.indent, const IndentStyle.tabs());
    b.kill();
  });

  test('a file deleted on disk while open is backed up and comes back after a quit', () async {
    File(p('gone.md')).writeAsStringSync('only copy left\n');
    final a = Run(root);
    await a.keeper.restore();
    await a.workspace.open(p('gone.md'));
    File(p('gone.md')).deleteSync();
    await a.workspace.checkDisk();
    await a.quit();

    final b = Run(root);
    final report = await b.keeper.restore();
    expect(report.unsaved, 1);
    expect(b.workspace.documents.single.controller.text, 'only copy left\n');
    b.kill();
  });

  test('changing only the line ending is backed up too', () async {
    File(p('le.txt')).writeAsStringSync('a\nb\n');
    final a = Run(root);
    await a.keeper.restore();
    final doc = await a.workspace.open(p('le.txt'));
    doc.changeFormat(doc.format.copyWith(lineEnding: LineEnding.crlf));
    await until(() async => (await a.backups()).length == 1);
    expect((await a.backups()).single.meta.format.lineEnding, LineEnding.crlf);
    a.kill();
  });

  test('the sidebar folder, visibility and width come back; a folder that is gone is dropped', () async {
    Directory(p('proj')).createSync();
    final a = Run(root);
    await a.keeper.restore();
    a.workspace.sidebar
      ..open(p('proj'))
      ..setWidth(300);
    await a.quit();

    final b = Run(root);
    await b.keeper.restore();
    expect(b.workspace.sidebar.folder, p('proj'));
    expect(b.workspace.sidebar.visible, isTrue);
    expect(b.workspace.sidebar.width, 300);
    b.workspace.sidebar.setVisible(false);
    await b.quit();

    Directory(p('proj')).deleteSync();
    final c = Run(root);
    await c.keeper.restore();
    expect(c.workspace.sidebar.folder, isNull);
    expect(c.workspace.sidebar.visible, isFalse);
    expect(c.workspace.sidebar.width, 300);
    c.kill();
  });
}
