import 'dart:io';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/document_io.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late Workspace ws;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('dn_ws_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await root.delete(recursive: true);
  });

  String p(String name) => '${root.path}/$name';

  test('new files are numbered and clean', () {
    final a = ws.newFile();
    final b = ws.newFile();
    expect((a.untitledNumber, b.untitledNumber), (1, 2));
    expect(a.dirty, isFalse);
    expect(ws.active, b);
    expect(a.format, const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf));
  });

  test('Windows new files use CRLF', () {
    final w = Workspace(copies: SaveCopies(Directory(p('c'))), windows: true);
    expect(w.newFile().format.lineEnding, LineEnding.crlf);
    w.dispose();
  });

  test('clipboard text becomes an unsaved document keeping its line endings', () {
    final doc = ws.fromClipboard('one\r\ntwo\r\n');
    expect(doc.dirty, isTrue);
    expect(doc.controller.text, 'one\ntwo\n');
    expect(doc.format.lineEnding, LineEnding.crlf);
    expect(ws.fromClipboard('x').format.lineEnding, LineEnding.lf);
  });

  test('editing marks dirty, cursor moves do not, saving clears it', () async {
    final doc = ws.newFile();
    doc.controller.selection = doc.controller.selection.copyWith();
    expect(doc.dirty, isFalse);
    doc.controller.text = 'hello';
    expect(doc.dirty, isTrue);
    final r = await ws.save(doc, path: p('h.txt'));
    expect(r, isA<Saved>());
    expect(doc.dirty, isFalse);
    expect(doc.path, p('h.txt'));
    expect(doc.untitledNumber, isNull);
    expect(await File(p('h.txt')).readAsString(), 'hello');
  });

  test('opening a file keeps its format, and opening it again reuses the tab', () async {
    await File(p('k.txt')).writeAsBytes(cp949Encode('가\r\n나\r\n').bytes!);
    final doc = await ws.open(p('k.txt'));
    expect(doc.format.encoding, TextEncoding.cp949);
    expect(doc.controller.text, '가\n나\n');
    ws.newFile();
    expect(await ws.open(p('k.txt')), same(doc));
    expect(ws.active, same(doc));
    expect(ws.documents, hasLength(2));
  });

  test('opening replaces a single untouched blank document', () async {
    ws.newFile();
    await File(p('a.txt')).writeAsString('a');
    await ws.open(p('a.txt'));
    expect(ws.documents.single.path, p('a.txt'));
  });

  test('closing picks a neighbour and empties to the start screen', () {
    final a = ws.newFile();
    final b = ws.newFile();
    final c = ws.newFile();
    ws.activate(1);
    ws.close(b);
    expect(ws.active, a);
    ws.close(a);
    expect(ws.active, c);
    ws.close(c);
    expect(ws.isEmpty, isTrue);
    expect(ws.active, isNull);
  });
}
