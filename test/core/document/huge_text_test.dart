import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/huge_text.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_huge_'));
  tearDown(() => deleteTempDir(root));

  Future<LineIndex> index(String path, TextEncoding e, {int start = 0, int every = 32}) async {
    final i = LineIndex(every: every)..checkpoints[0] = start;
    final done = Completer<void>();
    await indexLines(
      path,
      i,
      encoding: e,
      start: start,
      onProgress: () {
        if (i.done && !done.isCompleted) done.complete();
      },
    );
    await done.future;
    return i;
  }

  Future<List<String?>> lines(HugeTextSource s, List<int> which) async {
    for (final n in which) {
      s.line(n);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return [for (final n in which) s.line(n)];
  }

  test('UTF-8 with CRLF: counts lines, keeps a checkpoint every 32 lines, reads any page', () async {
    final f = File('${root.path}/a.txt')..writeAsStringSync([for (var i = 0; i < 1000; i++) '줄 $i'].join('\r\n'));
    final i = await index(f.path, TextEncoding.utf8);
    expect(i.lines, 1000);
    expect(i.checkpoints, hasLength(32)); // 0, 32, …, 992
    final s = HugeTextSource(f.path, index: i, encoding: TextEncoding.utf8, pageLines: 64);
    expect(await lines(s, [0, 63, 64, 500, 999]), ['줄 0', '줄 63', '줄 64', '줄 500', '줄 999']);
    await s.close();
  });

  test('UTF-16 LE after a BOM, and CP949', () async {
    final text = [for (var i = 0; i < 100; i++) '한글 $i'].join('\n');
    final units = <int>[0xFF, 0xFE];
    for (final c in text.codeUnits) {
      units.addAll([c & 0xFF, c >> 8]);
    }
    final f = File('${root.path}/u16.txt')..writeAsBytesSync(units);
    final i = await index(f.path, TextEncoding.utf16le, start: 2);
    expect(i.lines, 100);
    final s = HugeTextSource(f.path, index: i, encoding: TextEncoding.utf16le, start: 2, pageLines: 32);
    expect(await lines(s, [0, 40, 99]), ['한글 0', '한글 40', '한글 99']);
    await s.close();

    final g = File('${root.path}/cp.txt')..writeAsBytesSync([0xC7, 0xD1, 0x0A, 0xB1, 0xDB]); // 한\n글
    final j = await index(g.path, TextEncoding.cp949);
    final t = HugeTextSource(g.path, index: j, encoding: TextEncoding.cp949, pageLines: 32);
    expect(await lines(t, [0, 1]), ['한', '글']);
    await t.close();
  });

  test('very long lines are cut; the first page is readable before indexing', () async {
    final f = File('${root.path}/long.txt')..writeAsStringSync('${'x' * 50}\nshort');
    final s = HugeTextSource(f.path, index: LineIndex(), encoding: TextEncoding.utf8, maxLineChars: 10);
    expect(await lines(s, [0, 1]), ['${'x' * 10}…', 'short']);
    await s.close();
  });

  test('encoding from the head, without cutting a character in half', () {
    final head = Uint8List.fromList(utf8.encode('가나다\n라마'));
    final cut = Uint8List.sublistView(head, 0, head.length - 1); // 마 의 마지막 바이트가 잘렸다
    expect(detectHugeEncoding(cut).encoding, TextEncoding.utf8);
    expect(detectHugeEncoding(Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x41, 0x0A])).bomLength, 3);
  });

  test('resume: lines appended to a growing file are counted on, and the last line may grow', () async {
    final f = File('${root.path}/grow.log')..writeAsStringSync([for (var i = 0; i < 100; i++) 'a $i'].join('\n'));
    final i = await index(f.path, TextEncoding.utf8);
    expect(i.lines, 100);
    final s = HugeTextSource(f.path, index: i, encoding: TextEncoding.utf8, pageLines: 32);
    expect((await lines(s, [99])).single, 'a 99');
    // 마지막 줄이 이어지고 새 줄이 붙는다.
    f.writeAsStringSync(' more\n${[for (var k = 100; k < 150; k++) 'a $k'].join('\n')}\n', mode: FileMode.append);
    final done = Completer<void>();
    await indexLines(
      f.path,
      i,
      encoding: TextEncoding.utf8,
      resume: true,
      onProgress: () {
        if (i.done && !done.isCompleted) done.complete();
      },
    );
    await done.future;
    expect(i.lines, 151, reason: '150 lines and the empty one after the final newline');
    expect(i.checkpoints, hasLength(5)); // 0, 32, 64, 96, 128
    s.invalidateFrom(99);
    expect(await lines(s, [99, 100, 149]), ['a 99 more', 'a 100', 'a 149']);
    await s.close();
  });

  test('stopping the index leaves the file free to delete (Windows locks a file a dead isolate held)', () async {
    final f = File('${root.path}/big.log')..writeAsStringSync('a line of a log file\n' * 2000000); // 40 MB
    final stop = await indexLines(f.path, LineIndex(), encoding: TextEncoding.utf8, onProgress: () {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    stop();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    f.deleteSync();
  });
}
