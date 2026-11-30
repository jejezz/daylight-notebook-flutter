import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/document_io.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late SaveCopies copies;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('dn_doc_');
    copies = SaveCopies(Directory('${root.path}/copies'));
  });
  tearDown(() => root.delete(recursive: true));

  String p(String name) => '${root.path}/$name';

  test('CP949 file opened and saved unchanged keeps its bytes', () async {
    final bytes = cp949Encode('똠방각하\r\n설정 값을 확인하세요.\r\n').bytes!;
    await File(p('a.txt')).writeAsBytes(bytes);
    final doc = await readDocument(p('a.txt'));
    expect(doc.format, const TextFormat(encoding: TextEncoding.cp949, lineEnding: LineEnding.crlf));
    expect(doc.readOnly, isNull);
    final r = await saveDocument(p('a.txt'), doc.text, doc.format, copies);
    expect(r, isA<Saved>());
    expect(await File(p('a.txt')).readAsBytes(), bytes);
    expect(await copies.pending(), isEmpty);
    expect(Directory('${root.path}/copies').listSync(), isEmpty);
  });

  test('large file is decoded in another isolate', () async {
    final line = '2026-11-28 12:00:00 INFO 사용자 요청을 처리했습니다 id=12345\r\n';
    final bytes = cp949Encode(line * 30000).bytes!;
    expect(bytes.length, greaterThan(DocumentLimits.isolateBytes));
    await File(p('big.log')).writeAsBytes(bytes);
    final doc = await readDocument(p('big.log'));
    expect(doc.format.encoding, TextEncoding.cp949);
    expect(doc.sizeClass, SizeClass.normal);
    expect(doc.text.length, (line.length - 1) * 30000);
    await saveDocument(p('big.log'), doc.text, doc.format, copies);
    expect(await File(p('big.log')).readAsBytes(), bytes);
  });

  test('size classes and long lines', () {
    expect(sizeClassOf(DocumentLimits.largeBytes), SizeClass.normal);
    expect(sizeClassOf(DocumentLimits.largeBytes + 1), SizeClass.large);
    expect(sizeClassOf(DocumentLimits.hugeBytes + 1), SizeClass.huge);
  });

  test('a line over the hard limit opens read-only', () async {
    await File(p('long.txt')).writeAsString('x' * (DocumentLimits.hugeLine + 1));
    final doc = await readDocument(p('long.txt'));
    expect(doc.hasLongLines, isTrue);
    expect(doc.readOnly, ReadOnlyReason.lineTooLong);
  });

  test('binary opens read-only', () async {
    await File(p('b.bin')).writeAsBytes(List.generate(512, (i) => i % 256));
    expect((await readDocument(p('b.bin'))).readOnly, ReadOnlyReason.binary);
  });

  test('unencodable character does not touch the file', () async {
    await File(p('k.txt')).writeAsBytes(cp949Encode('가\r\n').bytes!);
    final doc = await readDocument(p('k.txt'));
    final r = await saveDocument(p('k.txt'), '가\n나 😀', doc.format, copies);
    expect(r, isA<Unencodable>());
    r as Unencodable;
    expect((r.line, r.column, r.character), (1, 2, '😀'));
    expect(await File(p('k.txt')).readAsBytes(), cp949Encode('가\r\n').bytes!);
  });

  test('saves a new file', () async {
    final r = await saveDocument(
      p('new.txt'),
      'a\nb\n',
      const TextFormat(encoding: TextEncoding.utf8, bom: true, lineEnding: LineEnding.crlf),
      copies,
    );
    expect(r, isA<Saved>());
    expect(await File(p('new.txt')).readAsBytes(), [0xEF, 0xBB, 0xBF, 0x61, 0x0D, 0x0A, 0x62, 0x0D, 0x0A]);
  });

  test('missing file throws', () async {
    expect(() => readDocument(p('none.txt')), throwsA(isA<PathNotFoundException>()));
  });

  group('safe write', () {
    test('writes through a symbolic link and keeps the link', () async {
      await File(p('real.txt')).writeAsString('old');
      await Link(p('link.txt')).create(p('real.txt'));
      final written = await writeFileSafely(p('link.txt'), Uint8List.fromList(utf8.encode('new')), copies);
      expect(await FileSystemEntity.isLink(p('link.txt')), isTrue);
      expect(await File(p('real.txt')).readAsString(), 'new');
      expect(written, await File(p('real.txt')).resolveSymbolicLinks());
    }, skip: Platform.isWindows ? 'needs developer mode for links' : false);

    test('keeps the executable bit and hard links', () async {
      await File(p('run.sh')).writeAsString('echo old');
      await Process.run('chmod', ['755', p('run.sh')]);
      await Process.run('ln', [p('run.sh'), p('hard.sh')]);
      await writeFileSafely(p('run.sh'), Uint8List.fromList(utf8.encode('echo new')), copies);
      expect((await File(p('run.sh')).stat()).modeString(), 'rwxr-xr-x');
      expect(await File(p('hard.sh')).readAsString(), 'echo new');
    }, skip: Platform.isWindows ? 'POSIX only' : false);

    test('read-only file is not touched', () async {
      await File(p('ro.txt')).writeAsString('keep');
      await Process.run('chmod', ['444', p('ro.txt')]);
      await expectLater(
        writeFileSafely(p('ro.txt'), Uint8List.fromList(utf8.encode('lost')), copies),
        throwsA(isA<SaveException>().having((e) => e.failure, 'failure', SaveFailure.notWritable)),
      );
      expect(await File(p('ro.txt')).readAsString(), 'keep');
      expect(await copies.pending(), isEmpty);
    }, skip: Platform.isWindows ? 'POSIX only' : false);

    test('a dangling link is not replaced by a file', () async {
      await Link(p('dangling')).create(p('nowhere'));
      await expectLater(
        writeFileSafely(p('dangling'), Uint8List(1), copies),
        throwsA(isA<SaveException>()),
      );
      expect(await FileSystemEntity.isLink(p('dangling')), isTrue);
    }, skip: Platform.isWindows ? 'needs developer mode for links' : false);

    test('pending copies from an interrupted save are found and discarded', () async {
      await File(p('x.txt')).writeAsString('original');
      // 쓰기 직전에 앱이 꺼진 상태를 흉내 낸다.
      final dir = Directory('${root.path}/copies')..createSync();
      File('${dir.path}/1-a').writeAsStringSync('original');
      File('${dir.path}/1-a.json').writeAsStringSync(jsonEncode({'path': p('x.txt'), 'startedAt': '2026-11-29T10:00:00.000'}));
      final pending = await copies.pending();
      expect(pending.single.originalPath, p('x.txt'));
      expect(File(pending.single.copyPath).readAsStringSync(), 'original');
      await copies.discard(pending.single);
      expect(await copies.pending(), isEmpty);
      expect(dir.listSync(), isEmpty);
    });
  });
}
