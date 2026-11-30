// 인코딩 감지 정확도 측정 (PLAN.md M1 1단계 "감지 표본을 실제 파일로 넓히기").
//
//   dart run tool/encoding/detect_corpus.dart [파일·폴더 ...]
//
// 인자가 없으면 이 저장소의 글(문서 *.md, 번역 *.arb, 소스 *.dart)을 표본으로 쓴다 — 한국어·영어·코드가 섞인 실제 글이다.
// 각 파일에서 여러 길이의 조각을 잘라 UTF-8 / CP949 / BOM 없는 UTF-16 LE·BE 로 바꾼 뒤 decodeText 로 감지해
// "글이 그대로 나왔는가"를 센다. ASCII 만인 조각은 UTF-8 과 CP949 가 같은 바이트라 어느 쪽이든 맞다.
// 결과는 docs/spikes/encoding.md 의 "M1 감지 표본" 표에 옮긴다.
//
//   dart run tool/encoding/detect_corpus.dart tool/encoding/samples
//
// samples/ 의 일본어(ja)·중국어(zh_cn, zh_tw) 글은 그 지역 인코딩(Shift-JIS, GBK, Big5)으로도 바꿔 본다 (C-05). 이
// 인코딩은 감지하지 않으므로 "맞음"은 0 에 가깝고, 볼 것은 "확신하며 틀림"(다른 글로 보이는데 확신 없음 표시도 없는 것)이다.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/text_codec.dart';
import 'package:daylight_notebook/core/document/text_format.dart';

const _lengths = [1, 2, 3, 5, 10, 30, 100, 1000, 10000];
const _perFileAndLength = 40;

void main(List<String> args) {
  final files = _collect(args.isEmpty ? ['PLAN.md', 'FEATURES.md', 'UI_UX.md', 'docs', 'lib/l10n', 'lib'] : args);
  final texts = <String>[];
  // 글마다 더 시험할 지역 인코딩 (samples/ 의 파일 이름).
  final regional = <TextEncoding?>[];
  for (final f in files) {
    try {
      final t = f.readAsStringSync().replaceAll('\r\n', '\n');
      if (t.isNotEmpty) {
        texts.add(t);
        regional.add(_regionOf(f.path));
      }
    } on FileSystemException {
      // 읽지 못하는 파일은 건너뛴다.
    }
  }
  stdout.writeln('표본 파일 ${texts.length}개');
  final random = Random(1);
  // (인코딩, 길이) → [시도, 맞음, 확신하며 틀림, 확신 없음]
  final table = <(TextEncoding, int), List<int>>{};
  final wrongExamples = <String>[];
  final unsureExamples = <String>[];
  final examples = <(TextEncoding, int, String), int>{};

  for (final length in _lengths) {
    for (final (index, text) in texts.indexed) {
      if (text.length < length) continue;
      for (var n = 0; n < _perFileAndLength; n++) {
        // 서로게이트 쌍을 자르지 않게 시작을 고른다.
        var start = random.nextInt(text.length - length + 1);
        if (start > 0 && _isLow(text.codeUnitAt(start))) start--;
        var end = min(text.length, start + length);
        if (end < text.length && _isLow(text.codeUnitAt(end))) end++;
        final piece = text.substring(start, end);
        for (final encoding in TextEncoding.values) {
          final bytes = encoding == regional[index]
              ? encodeText(piece, TextFormat(encoding: encoding, lineEnding: LineEnding.lf)).bytes
              : _encode(piece, encoding);
          if (bytes == null) continue; // CP949 로 못 쓰는 글자(이모지 등)
          final d = decodeText(bytes);
          final row = table.putIfAbsent((encoding, length), () => [0, 0, 0, 0]);
          row[0]++;
          final right = d.text == piece.replaceAll('\r', '\n') && d.problem == null;
          if (right) {
            row[1]++;
          } else if (d.confident) {
            row[2]++;
            if (examples.update((encoding, length, 'wrong'), (v) => v + 1, ifAbsent: () => 1) <= 3) {
              wrongExamples.add('${encoding.name} $length자 → ${d.format.encoding.name}: ${jsonEncode(piece)}');
            }
          }
          if (!d.confident) {
            row[3]++;
            if (right &&
                encoding == TextEncoding.cp949 &&
                examples.update((encoding, length, 'unsure'), (v) => v + 1, ifAbsent: () => 1) <= 2) {
              unsureExamples.add('cp949 $length자 확신 없음: ${jsonEncode(piece.length > 120 ? piece.substring(0, 120) : piece)}');
            }
          }
        }
      }
    }
  }

  stdout.writeln('\n| 인코딩 | 길이(자) | 조각 | 맞음 | 확신하며 틀림 | 확신 없음 |');
  stdout.writeln('|---|---|---|---|---|---|');
  for (final encoding in TextEncoding.values) {
    for (final length in _lengths) {
      final r = table[(encoding, length)];
      if (r == null) continue;
      String pct(int v) => '${(100 * v / r[0]).toStringAsFixed(1)}%';
      stdout.writeln('| ${encoding.name} | $length | ${r[0]} | ${pct(r[1])} | ${r[2]} | ${pct(r[3])} |');
    }
  }
  if (wrongExamples.isNotEmpty) {
    stdout.writeln('\n확신하며 틀린 예:');
    wrongExamples.forEach(stdout.writeln);
  }
  if (unsureExamples.isNotEmpty) {
    stdout.writeln('\n맞았지만 확신 없음 (CP949):');
    unsureExamples.forEach(stdout.writeln);
  }
}

TextEncoding? _regionOf(String path) => switch (path.split(RegExp(r'[/\\]')).last) {
  'ja.txt' => TextEncoding.shiftJis,
  'zh_cn.txt' => TextEncoding.gbk,
  'zh_tw.txt' => TextEncoding.big5,
  _ => null,
};

bool _isLow(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

Uint8List? _encode(String text, TextEncoding encoding) => switch (encoding) {
  TextEncoding.utf8 => Uint8List.fromList(utf8.encode(text)),
  TextEncoding.cp949 => cp949Encode(text).bytes,
  TextEncoding.utf16le || TextEncoding.utf16be => _utf16(text, le: encoding == TextEncoding.utf16le),
  // 감지하지 않는 인코딩 (C-05) 은 표본을 만들지 않는다.
  _ => null,
};

Uint8List _utf16(String text, {required bool le}) {
  final out = Uint8List(text.length * 2);
  for (var i = 0; i < text.length; i++) {
    final u = text.codeUnitAt(i);
    out[2 * i + (le ? 0 : 1)] = u & 0xFF;
    out[2 * i + (le ? 1 : 0)] = u >> 8;
  }
  return out;
}

List<File> _collect(List<String> paths) => [
  for (final p in paths)
    if (FileSystemEntity.isDirectorySync(p))
      for (final e in Directory(p).listSync(recursive: true))
        if (e is File && RegExp(r'\.(md|arb|dart|txt)$').hasMatch(e.path) && !e.path.contains('cp949_table'))
          e
    else if (File(p).existsSync())
      File(p),
];
