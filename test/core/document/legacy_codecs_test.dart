import 'dart:typed_data';

import 'package:daylight_notebook/core/document/legacy_codecs.dart';
import 'package:daylight_notebook/core/document/text_codec.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List hex(String s) => Uint8List.fromList([for (final h in s.split(' ')) int.parse(h, radix: 16)]);

void main() {
  // 바이트는 CPython 의 코덱으로 확인한 값 (tool/encoding/gen_legacy_tables.py 와 같은 출처).
  final samples = <(LegacyCodec, String, String)>[
    (DoubleByteCodec.shiftJis, 'こんにちは', '82 b1 82 f1 82 c9 82 bf 82 cd'),
    (DoubleByteCodec.shiftJis, 'aｱb', '61 b1 62'), // 반각 가나는 한 바이트
    (DoubleByteCodec.gbk, '中文', 'd6 d0 ce c4'),
    (DoubleByteCodec.big5, '中文', 'a4 a4 a4 e5'),
    (SingleByteCodec.windows(1251), 'Привет', 'cf f0 e8 e2 e5 f2'),
    (SingleByteCodec.windows(1252), '€', '80'),
  ];

  test('known characters decode and encode to the same bytes as CPython', () {
    for (final (codec, text, bytes) in samples) {
      expect(codec.decode(hex(bytes)), text, reason: text);
      expect(codec.encode(text).bytes, hex(bytes), reason: text);
    }
  });

  test('Shift-JIS: the NEC and IBM copies of a character both read, and it is written the way Windows writes it', () {
    final c = DoubleByteCodec.shiftJis;
    expect(c.decode(hex('87 9a')), '∵');
    expect(c.decode(hex('81 e6')), '∵');
    expect(c.encode('∵').bytes, hex('81 e6'));
  });

  test('strict: a broken pair is not decoded; a character the code page lacks is reported where it is', () {
    expect(DoubleByteCodec.shiftJis.decode(hex('82')), isNull); // 앞 바이트만
    expect(DoubleByteCodec.big5.decode(hex('a4 20')), isNull);
    final r = DoubleByteCodec.shiftJis.encode('ab한');
    expect((r.bytes, r.failedAt), (null, 2));
    expect(SingleByteCodec.windows(1252).encode('x中').failedAt, 1);
  });

  test('every character in the double-byte tables round-trips', () {
    for (final codec in [DoubleByteCodec.shiftJis, DoubleByteCodec.gbk, DoubleByteCodec.big5]) {
      var checked = 0;
      for (var lead = 0x81; lead <= 0xFE; lead++) {
        for (var trail = 0x40; trail <= 0xFE; trail++) {
          final text = codec.decode(Uint8List.fromList([lead, trail]));
          if (text == null || text.length != 1) continue;
          final again = codec.decode(codec.encode(text).bytes!);
          expect(again, text);
          checked++;
        }
      }
      expect(checked, greaterThan(9000));
    }
  });

  test('Windows-125x: every byte is a character and comes back the same (undefined ones as C1 controls)', () {
    for (var page = 1250; page <= 1258; page++) {
      final codec = SingleByteCodec.windows(page);
      final all = Uint8List.fromList([for (var b = 0; b < 256; b++) b]);
      expect(codec.encode(codec.decode(all)).bytes, all, reason: 'Windows-$page');
    }
    expect(SingleByteCodec.windows(1252).decode(hex('81')), '\u0081');
  });

  test('through the document codec: chosen encoding, CRLF restored on save, no BOM', () {
    final bytes = hex('82 a0 0d 0a 82 a2'); // あ CRLF い
    final d = decodeText(bytes, encoding: TextEncoding.shiftJis);
    expect(d.text, 'あ\nい');
    expect(d.format.encoding, TextEncoding.shiftJis);
    expect(d.format.lineEnding, LineEnding.crlf);
    expect(d.problem, isNull);
    expect(encodeText(d.text, d.format).bytes, bytes);
    expect(d.format.copyWith(bom: true).bom, isFalse);
    // 감지는 하지 않는다: 지정하지 않으면 지금까지처럼 UTF-8·CP949 로 본다.
    expect(decodeText(bytes).format.encoding, isNot(TextEncoding.shiftJis));
    // 맞지 않는 바이트로 다시 열면 읽기 전용.
    expect(decodeText(hex('82'), encoding: TextEncoding.shiftJis).problem, DecodeProblem.undecodable);
  });
}
