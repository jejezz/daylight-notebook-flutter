import 'dart:io';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/hex_source.dart';
import 'package:daylight_notebook/core/document/text_codec.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_hex_'));
  tearDown(() => deleteTempDir(root));

  File write(String name, List<int> bytes) => File('${root.path}/$name')..writeAsBytesSync(bytes);

  test('pages are read when first asked for, and only the recent ones are kept', () async {
    final f = write('a.bin', [for (var i = 0; i < 1000; i++) i & 0xFF]);
    var loads = 0;
    final s = HexSource(f.path, pageSize: 100, maxPages: 2)..onLoaded = () => loads++;
    expect(s.byteAt(5), isNull, reason: 'not read yet');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(s.byteAt(5), 5);
    expect(s.byteAt(250), isNull);
    expect(s.byteAt(950), isNull);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect((s.byteAt(250), s.byteAt(950)), (250, 950 & 0xFF));
    expect(loads, 3);
    expect(s.byteAt(5), isNull, reason: 'the first page was dropped (2 pages kept)');
    expect(s.byteAt(5000), isNull);
    await s.close();
  });

  test('find bytes: across chunk edges, wrapping round, or not at all', () {
    final data = Uint8List(100)..setAll(98, [0xAB, 0xCD]);
    data.setAll(10, [0xAB, 0xCD]);
    final f = write('b.bin', data);
    final p = Uint8List.fromList([0xAB, 0xCD]);
    expect(findBytesSync(f.path, p, 0, chunk: 7), 10);
    expect(findBytesSync(f.path, p, 11, chunk: 7), 98);
    expect(findBytesSync(f.path, p, 99, chunk: 7), 10, reason: 'wraps round to the start');
    expect(findBytesSync(f.path, Uint8List.fromList([0xEE]), 0, chunk: 7), -1);
    // 쪽 경계에 걸친 일치 (chunk 10: 9|10).
    final g = write('c.bin', Uint8List(30)..setAll(9, [1, 2, 3]));
    expect(findBytesSync(g.path, Uint8List.fromList([1, 2, 3]), 0, chunk: 10), 9);
  });

  test('patterns and offsets', () {
    expect(parsePattern('4D 5a', hex: true), [0x4D, 0x5A]);
    expect(parsePattern('4d5a90', hex: true), [0x4D, 0x5A, 0x90]);
    expect(parsePattern('4D 5', hex: true), isNull);
    expect(parsePattern('xyz', hex: true), isNull);
    expect(parsePattern('한', hex: false), [0xED, 0x95, 0x9C]);
    expect(parseOffset('0x1F40'), 0x1F40);
    expect(parseOffset('1f40h'), 0x1F40);
    expect(parseOffset('1F40'), 0x1F40);
    expect(parseOffset('8000'), 8000);
    expect(parseOffset('1_000'), 1000);
    expect(parseOffset('zz'), isNull);
  });

  test('binary or not, from the head of a file', () {
    expect(looksBinary(Uint8List.fromList('MZ\x00\x01\x02'.codeUnits), fileLength: 5), isTrue);
    expect(looksBinary(Uint8List.fromList('plain text'.codeUnits), fileLength: 10), isFalse);
    // BOM 없는 UTF-16 LE 글: NUL 이 있지만 글이다.
    final utf16 = Uint8List.fromList([
      for (final c in 'hello text'.codeUnits) ...[c, 0],
    ]);
    expect(looksBinary(utf16, fileLength: utf16.length), isFalse);
    expect(looksBinary(Uint8List.fromList([0xFF, 0xFE, 0x41, 0x00]), fileLength: 4), isFalse);
  });
}
