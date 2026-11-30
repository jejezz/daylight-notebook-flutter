// 자동 저장(F-12). 실제 파일과 실제 시간으로.

import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/auto_save.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/temp_dir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Workspace ws;
  late AutoSaver saver;
  late bool on;
  late List<(EditorDocument, Object)> problems;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_auto_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    on = true;
    problems = [];
    saver = AutoSaver(
      workspace: ws,
      enabled: () => on,
      onProblem: (d, c) => problems.add((d, c)),
      delay: const Duration(milliseconds: 60),
    );
  });
  tearDown(() async {
    saver.dispose();
    ws.dispose();
    await deleteTempDir(root);
  });

  File file(String name, [String text = 'one\n']) => File('${root.path}/$name')..writeAsStringSync(text);
  Future<void> wait([int ms = 400]) => Future<void>.delayed(Duration(milliseconds: ms));
  Future<void> until(bool Function() done) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!done()) {
      if (DateTime.now().isAfter(deadline)) fail('timed out');
      await wait(20);
    }
  }

  test('a changed file is saved after typing stops', () async {
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'two';
    expect(f.readAsStringSync(), 'one\n', reason: '바로 쓰지 않는다');
    await until(() => !doc.dirty);
    expect(f.readAsStringSync(), 'two');
  });

  test('nothing is saved while it is off, and turning it on saves what was changed', () async {
    on = false;
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'two';
    await wait();
    expect(f.readAsStringSync(), 'one\n');
    on = true;
    saver.scheduleAll();
    await until(() => !doc.dirty);
    expect(f.readAsStringSync(), 'two');
  });

  test('leaving the window saves at once; new documents and locked ones are left alone', () async {
    final f = file('a.txt');
    final g = file('b.txt');
    final doc = await ws.open(f.path);
    final locked = await ws.open(g.path);
    final untitled = ws.fromClipboard('new');
    doc.controller.text = 'two';
    locked.controller.text = 'changed';
    locked.toggleReadOnly();
    await saver.flush();
    expect(f.readAsStringSync(), 'two');
    expect(g.readAsStringSync(), 'one\n');
    expect(untitled.dirty, isTrue);
    expect(untitled.path, isNull);
  });

  test('a file with mixed line endings, or one being asked about, waits for the user', () async {
    final mixed = file('mixed.txt', 'a\r\nb\nc\r\n');
    final f = file('a.txt');
    final m = await ws.open(mixed.path);
    final doc = await ws.open(f.path);
    m.controller.text = 'changed';
    await saver.hold(doc, () async {
      doc.controller.text = 'two';
      await saver.flush();
      await wait();
      expect(f.readAsStringSync(), 'one\n');
    });
    expect(mixed.readAsStringSync(), 'a\r\nb\nc\r\n');
    await until(() => !doc.dirty);
    expect(f.readAsStringSync(), 'two');
  });

  test('a file changed by another program is not written over', () async {
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'mine';
    f.writeAsStringSync('theirs, longer\n');
    await until(() => doc.external == ExternalChange.modified);
    await wait();
    expect(f.readAsStringSync(), 'theirs, longer\n');
    expect(doc.controller.text, 'mine');
    expect(problems, isEmpty);
  });

  test('a deleted file is not created again', () async {
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'mine';
    f.deleteSync();
    await until(() => doc.external == ExternalChange.deleted);
    await wait();
    expect(f.existsSync(), isFalse);
  });

  test('a character the encoding cannot write is reported once, until the text changes', () async {
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.changeFormat(doc.format.copyWith(encoding: TextEncoding.windows1252));
    doc.controller.text = '한';
    await until(() => problems.isNotEmpty);
    await wait();
    saver.schedule(doc);
    await wait();
    expect(problems, hasLength(1));
    expect(f.readAsStringSync(), 'one\n');
    doc.controller.text = 'ok';
    await until(() => !doc.dirty);
    expect(f.readAsStringSync(), 'ok');
  });

  test('text typed while a file is being written stays unsaved', () async {
    on = false;
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'first';
    final saving = ws.save(doc);
    expect(ws.isSaving(doc), isTrue);
    doc.controller.text = 'second';
    await saving;
    expect(f.readAsStringSync(), 'first');
    expect(doc.dirty, isTrue);
    await ws.save(doc);
    expect(f.readAsStringSync(), 'second');
    expect(doc.dirty, isFalse);
  });

  test('two saves of one document run one after the other', () async {
    on = false;
    final f = file('a.txt');
    final doc = await ws.open(f.path);
    doc.controller.text = 'A';
    final one = ws.save(doc);
    doc.controller.text = 'B';
    final two = ws.save(doc);
    await Future.wait([one, two]);
    expect(f.readAsStringSync(), 'B');
    expect(doc.dirty, isFalse);
    expect(ws.isSaving(doc), isFalse);
  });
}
