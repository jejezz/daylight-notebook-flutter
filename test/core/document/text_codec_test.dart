import 'dart:convert';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/cp949_table.dart';
import 'package:daylight_notebook/core/document/text_codec.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List hex(String h) =>
    Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

Uint8List roundTrip(Uint8List bytes) {
  final d = decodeText(bytes);
  final r = encodeText(d.text, d.format);
  expect(r.ok, isTrue);
  return r.bytes!;
}

void main() {
  group('cp949', () {
    test('decodes and encodes known characters (KS X 1001 and extended)', () {
      expect(cp949Decode(hex('b0a1c7d1')), '가한');
      expect(cp949Decode(hex('8c63b9e6b0a2c7cf')), '똠방각하');
      expect(cp949Encode('뷁①€').bytes, hex('94eea8e7a2e6'));
    });

    test('every table entry round-trips', () {
      final table = base64.decode(cp949TableBase64).buffer.asUint16List();
      var count = 0;
      for (var i = 0; i < table.length; i++) {
        if (table[i] == 0) continue;
        count++;
        final bytes = Uint8List.fromList([0x81 + i ~/ 190, 0x41 + i % 190]);
        final text = cp949Decode(bytes);
        expect(text, String.fromCharCode(table[i]));
        expect(cp949Encode(text!).bytes, bytes);
      }
      expect(count, 17048 + 188);
    });

    test('user-defined area maps to the private use area like Windows', () {
      expect(cp949Decode(hex('c9a1'))!.codeUnitAt(0), 0xE000);
      expect(cp949Decode(hex('c9fe'))!.codeUnitAt(0), 0xE05D);
      expect(cp949Decode(hex('fea1'))!.codeUnitAt(0), 0xE05E);
      expect(cp949Decode(hex('fefe'))!.codeUnitAt(0), 0xE0BB);
    });

    test('strict: broken bytes fail instead of being replaced', () {
      expect(cp949Decode(hex('b0')), isNull);
      expect(cp949Decode(hex('b020')), isNull);
      expect(cp949Decode(hex('80')), isNull);
    });

    test('reports the first character it cannot encode', () {
      final r = cp949Encode('ab가😀');
      expect(r.bytes, isNull);
      expect(r.failedAt, 3);
    });
  });

  group('detect', () {
    test('BOMs', () {
      expect(
        decodeText(hex('efbbbf41')).format,
        const TextFormat(encoding: TextEncoding.utf8, bom: true, lineEnding: LineEnding.lf),
      );
      final le = decodeText(hex('fffe41000a00'));
      expect(le.format.encoding, TextEncoding.utf16le);
      expect(le.format.bom, isTrue);
      expect(le.text, 'A\n');
      final be = decodeText(hex('feff00410042'));
      expect((be.format.encoding, be.text), (TextEncoding.utf16be, 'AB'));
    });

    test('UTF-16 without BOM', () {
      final text = 'hello world, 안녕하세요\r\n' * 10;
      final le = Uint8List(text.length * 2);
      for (var i = 0; i < text.length; i++) {
        le[i * 2] = text.codeUnitAt(i) & 0xFF;
        le[i * 2 + 1] = text.codeUnitAt(i) >> 8;
      }
      final d = decodeText(le);
      expect(d.format.encoding, TextEncoding.utf16le);
      expect(d.format.bom, isFalse);
      expect(d.confident, isFalse);
      expect(d.text, text.replaceAll('\r\n', '\n'));
      expect(roundTrip(le), le);
    });

    test('binary', () {
      final d = decodeText(Uint8List.fromList(List.generate(1024, (i) => i % 256)));
      expect(d.problem, DecodeProblem.binary);
    });

    test('UTF-8 and plain ASCII', () {
      expect(decodeText(utf8.encode('안녕 UTF-8\n')).format.encoding, TextEncoding.utf8);
      final ascii = decodeText(utf8.encode('plain'));
      expect((ascii.format.encoding, ascii.confident, ascii.problem), (TextEncoding.utf8, true, null));
    });

    test('Korean CP949', () {
      final bytes = cp949Encode('안녕하세요. 이 파일은 메모장에서 저장한 한글 문서입니다.\r\n').bytes!;
      final d = decodeText(bytes);
      expect((d.format.encoding, d.confident, d.problem), (TextEncoding.cp949, true, null));
      expect(d.text, '안녕하세요. 이 파일은 메모장에서 저장한 한글 문서입니다.\n');
    });

    test('one Korean word is CP949 but not confident', () {
      // 한글이 몇 자뿐이라 한국어라고 확신하지 않는다.
      final d = decodeText(cp949Encode('owner,홍길동\r\n').bytes!);
      expect((d.format.encoding, d.confident), (TextEncoding.cp949, false));
    });

    test('CP949 that is also valid UTF-8: rare UTF-8 letters mean Korean, otherwise UTF-8 but unsure', () {
      // '홍' = C8 AB 는 UTF-8 로 'ȫ' (라틴 확장 B, 실제 글에 거의 없다) → 한국어.
      final hong = decodeText(cp949Encode('홍').bytes!);
      expect((hong.format.encoding, hong.text, hong.confident), (TextEncoding.cp949, '홍', false));
      // '창' = C3 A2 는 UTF-8 로 'â' 이기도 하다 → UTF-8 로 두되 확신 없음 (상태 줄에서 CP949 로 다시 열 수 있다).
      final code = decodeText(cp949Encode('  return null; // 창').bytes!);
      expect((code.format.encoding, code.confident), (TextEncoding.utf8, false));
    });

    test('real UTF-8 accents stay confident UTF-8 when there are many of them', () {
      final french = decodeText(
        utf8.encode('Le café était très animé, déjà plein à midi; même là-bas, où était-il ? ' * 2),
      );
      expect((french.format.encoding, french.confident), (TextEncoding.utf8, true));
      final korean = decodeText(utf8.encode('한글 UTF-8 café'));
      expect((korean.format.encoding, korean.confident), (TextEncoding.utf8, true));
    });

    test('short UTF-16 without BOM, Korean or Latin, in either byte order', () {
      Uint8List utf16(String s, {required bool le}) {
        final out = Uint8List(s.length * 2);
        for (var i = 0; i < s.length; i++) {
          out[2 * i + (le ? 0 : 1)] = s.codeUnitAt(i) & 0xFF;
          out[2 * i + (le ? 1 : 0)] = s.codeUnitAt(i) >> 8;
        }
        return out;
      }

      for (final s in ['대신 ', 'test', '편집기 둘', 'a = 1;\n']) {
        for (final le in [true, false]) {
          final d = decodeText(utf16(s, le: le));
          expect(d.format.encoding, le ? TextEncoding.utf16le : TextEncoding.utf16be, reason: '$s $le');
          expect((d.text, d.problem, d.confident), (s, null, false), reason: '$s $le');
        }
      }
    });

    test('Chinese GBK and Latin-1 are not confident and still round-trip', () {
      for (final bytes in [hex('c4e3bac3d6d0cec4'), hex('dc626572')]) {
        final d = decodeText(bytes);
        expect(d.confident, isFalse, reason: bytes.toString());
        if (d.problem == null) expect(roundTrip(bytes), bytes);
      }
    });

    test('undecodable bytes are read-only', () {
      final d = decodeText(hex('41ff42'));
      expect(d.problem, DecodeProblem.undecodable);
    });

    test('reopen with a chosen encoding', () {
      final bytes = cp949Encode('가한').bytes!;
      expect(decodeText(bytes, encoding: TextEncoding.cp949).text, '가한');
      expect(decodeText(bytes, encoding: TextEncoding.utf8).problem, DecodeProblem.undecodable);
      final withBom = hex('efbbbf41');
      expect(decodeText(withBom, encoding: TextEncoding.utf8).format.bom, isTrue);
      expect(decodeText(withBom, encoding: TextEncoding.utf8).text, 'A');
    });
  });

  group('line endings', () {
    test('counts, normalizes and keeps the dominant ending', () {
      final d = decodeText(utf8.encode('a\r\nbb\r\nccc\n'));
      expect((d.lines.crlf, d.lines.lf, d.lines.cr), (2, 1, 0));
      expect(d.lines.mixed, isTrue);
      expect(d.format.lineEnding, LineEnding.crlf);
      expect(d.text, 'a\nbb\nccc\n');
      expect(d.lines.longestLine, 3);
    });

    test('CR only', () {
      final d = decodeText(utf8.encode('a\rb'));
      expect((d.format.lineEnding, d.text, d.lines.mixed), (LineEnding.cr, 'a\nb', false));
    });

    test('no line ending uses the default', () {
      expect(
        decodeText(utf8.encode('one line'), defaultLineEnding: LineEnding.crlf).format.lineEnding,
        LineEnding.crlf,
      );
    });

    test('longest line is measured', () {
      final d = decodeText(utf8.encode('ab\n${'x' * 12000}\r\nc'));
      expect(d.lines.longestLine, 12000);
      expect(d.lines.lineCount, 3);
    });
  });

  group('round trip keeps bytes', () {
    final samples = <String, Uint8List>{
      'utf8 lf': utf8.encode('안녕\nhello\n'),
      'utf8 crlf no final newline': utf8.encode('a\r\nb'),
      'utf8 bom crlf': Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('가\r\n나\r\n')]),
      'utf8 emoji': utf8.encode('😀 ok\n'),
      'cp949 crlf': cp949Encode('똠방각하 펲 뷁\r\n두 번째 줄\r\n').bytes!,
      'cp949 user-defined': hex('b0a1c9a10d0a'),
      'utf16le bom crlf': hex('fffe41000d000a004200'),
      'utf16be bom lf': hex('feff0041000a'),
      'empty': Uint8List(0),
    };
    for (final entry in samples.entries) {
      test(entry.key, () => expect(roundTrip(entry.value), entry.value));
    }
  });

  group('encode', () {
    test('converts line endings and encoding on request', () {
      final r = encodeText('가\n나', const TextFormat(encoding: TextEncoding.cp949, lineEnding: LineEnding.crlf));
      expect(r.bytes, hex('b0a10d0ab3aa'));
      final cr = encodeText('a\nb', const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.cr));
      expect(cr.bytes, hex('610d62'));
    });

    test('unencodable character in CP949', () {
      final r = encodeText('가\n나😀', const TextFormat(encoding: TextEncoding.cp949, lineEnding: LineEnding.crlf));
      expect((r.ok, r.failedAt), (false, 3));
      expect(lineColumnAt('가\n나😀', 3), (line: 1, column: 1));
    });

    test('lone surrogate is not silently replaced in UTF-8', () {
      final r = encodeText('a\uD800b', const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf));
      expect((r.ok, r.failedAt), (false, 1));
    });

    test('CP949 never gets a BOM', () {
      const f = TextFormat(encoding: TextEncoding.utf8, bom: true, lineEnding: LineEnding.lf);
      expect(f.copyWith(encoding: TextEncoding.cp949).bom, isFalse);
      expect(f.encodingLabel, 'UTF-8 BOM');
    });
  });
}
