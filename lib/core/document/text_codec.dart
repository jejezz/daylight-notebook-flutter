// 바이트 ↔ 글. 인코딩 감지, 해석, 줄끝 정리와 그 반대 (PLAN.md §4.4).
// 감지는 tool/spikes/encoding/lib/detect.dart 에서 옮겨 왔다. 달라진 곳: 감지와 해석을 한 번에 해서
// 큰 파일을 두 번 해석하지 않는다, 인코딩을 지정해 다시 열 수 있다 (C-04), 줄끝을 함께 센다.
//
// 편집기에는 항상 LF 로 정리한 글을 넘기고, 원래 줄끝은 TextFormat 에 기억했다가 저장할 때 되돌린다.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'cp949.dart';
import 'legacy_codecs.dart';
import 'text_format.dart';

/// 읽기 전용으로 열어야 하는 이유. 이 경우 저장하면 원래 바이트를 되살릴 수 없다.
enum DecodeProblem {
  /// NUL 바이트가 있다. M3 의 Hex 보기 전까지는 대체 글자로 보여 준다.
  binary,

  /// 감지한(또는 지정한) 인코딩으로 해석되지 않는다.
  undecodable,
}

/// 줄끝 개수와 가장 긴 줄 (§4.3 의 긴 줄 보호에 쓴다).
class LineStats {
  const LineStats({this.lf = 0, this.crlf = 0, this.cr = 0, this.longestLine = 0});

  final int lf;
  final int crlf;
  final int cr;

  /// UTF-16 길이 기준.
  final int longestLine;

  int get lineCount => lf + crlf + cr + 1;

  /// 줄끝이 두 종류 이상 섞였는지. 저장하면 한 종류로 바뀌므로 저장 전에 알린다 (C-07).
  bool get mixed => (lf > 0 ? 1 : 0) + (crlf > 0 ? 1 : 0) + (cr > 0 ? 1 : 0) > 1;

  /// 가장 많이 쓰인 줄끝. 줄끝이 없으면 null.
  LineEnding? get dominant {
    if (lf == 0 && crlf == 0 && cr == 0) return null;
    if (crlf >= lf && crlf >= cr) return LineEnding.crlf;
    if (lf >= cr) return LineEnding.lf;
    return LineEnding.cr;
  }
}

class DecodedText {
  const DecodedText({
    required this.text,
    required this.format,
    required this.lines,
    this.confident = true,
    this.problem,
  });

  /// 줄끝을 LF 로 정리한 글.
  final String text;
  final TextFormat format;
  final LineStats lines;

  /// false 면 상태 줄에 알리고 다른 인코딩으로 다시 열 수 있게 한다.
  final bool confident;

  /// null 이 아니면 읽기 전용.
  final DecodeProblem? problem;
}

/// [bytes] 를 해석한다. [encoding] 을 주면 감지하지 않고 그 인코딩으로 해석한다 (BOM 은 그래도 알아본다).
/// [defaultLineEnding] 은 줄끝이 하나도 없을 때 쓸 값.
DecodedText decodeText(Uint8List bytes, {TextEncoding? encoding, LineEnding defaultLineEnding = LineEnding.lf}) {
  final bom = _bomOf(bytes);
  final _Decoded decoded;
  if (encoding != null) {
    final useBom = bom != null && bom.$1 == encoding;
    final text = _decodeAs(bytes, encoding, useBom ? bom.$2 : 0);
    decoded = text == null
        ? _Decoded(_fallback(bytes), encoding, false, false, DecodeProblem.undecodable)
        : _Decoded(text, encoding, useBom, true, null);
  } else {
    decoded = _detect(bytes, bom);
  }
  return _finish(decoded, defaultLineEnding);
}

class _Decoded {
  const _Decoded(this.text, this.encoding, this.bom, this.confident, this.problem);

  final String text;
  final TextEncoding encoding;
  final bool bom;
  final bool confident;
  final DecodeProblem? problem;
}

/// (BOM 이 가리키는 인코딩, BOM 길이)
(TextEncoding, int)? _bomOf(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) return (TextEncoding.utf8, 3);
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) return (TextEncoding.utf16le, 2);
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) return (TextEncoding.utf16be, 2);
  return null;
}

_Decoded _detect(Uint8List bytes, (TextEncoding, int)? bom) {
  if (bom != null) {
    final text = _decodeAs(bytes, bom.$1, bom.$2);
    if (text != null) return _Decoded(text, bom.$1, true, true, null);
    return _Decoded(_fallback(bytes), bom.$1, true, false, DecodeProblem.undecodable);
  }

  final head = min(bytes.length, 64 * 1024);
  var zeros = false;
  for (var i = 0; i < head; i++) {
    if (bytes[i] == 0) {
      zeros = true;
      break;
    }
  }
  if (zeros) {
    // NUL 이 있으면 BOM 없는 UTF-16 이거나 바이너리다. 두 바이트 순서로 읽어 보아 글자가 거의 다 글에 쓰이는 글자인 쪽을 고른다.
    // (한쪽 절반의 0 만 세면 짧은 한글 UTF-16 을 놓친다: '대' = U+B300 은 LE 로 00 B3 이다.)
    if (_utf16Guess(bytes, head) case final utf16?) {
      return _Decoded(_decodeAs(bytes, utf16, 0)!, utf16, false, false, null);
    }
    return _Decoded(_fallback(bytes), TextEncoding.utf8, false, true, DecodeProblem.binary);
  }

  final utf = _decodeAs(bytes, TextEncoding.utf8, 0);
  if (utf != null) {
    return switch (_alsoKorean(bytes, utf)) {
      _Ambiguity.none => _Decoded(utf, TextEncoding.utf8, false, true, null),
      _Ambiguity.unsure => _Decoded(utf, TextEncoding.utf8, false, false, null),
      _Ambiguity.korean => _Decoded(cp949Decode(bytes)!, TextEncoding.cp949, false, false, null),
    };
  }

  final korean = cp949Decode(bytes);
  if (korean == null) {
    // 공백 없는 한글만의 UTF-16 은 NUL 이 없을 수 있다.
    if (_utf16Guess(bytes, head) case final utf16?) {
      return _Decoded(_decodeAs(bytes, utf16, 0)!, utf16, false, false, null);
    }
    return _Decoded(_fallback(bytes), TextEncoding.utf8, false, false, DecodeProblem.undecodable);
  }
  final p = cp949Profile(bytes);
  final share = (p.hangul + p.symbols) / p.pairs;
  if (share >= 0.9 && p.hangul > 0) return _Decoded(korean, TextEncoding.cp949, false, p.pairs >= 4, null);
  // 한국어로 보기 어렵다. 다른 지역 인코딩(C-05, M2)이 생기기 전까지는 CP949 로 보여 주되 확신 없음으로 둔다.
  // 해석은 됐으므로 바이트는 그대로 되돌릴 수 있다.
  return _Decoded(korean, TextEncoding.cp949, false, false, null);
}

/// 파일 앞부분 [head] 만 보고 바이너리인지 (W-04: Hex 로 열지). [decodeText] 와 같은 규칙: BOM 이 없고 NUL 이 있으며
/// BOM 없는 UTF-16 으로도 보이지 않는다. 길이가 홀수인 파일은 UTF-16 일 수 없다.
bool looksBinary(Uint8List head, {required int fileLength}) {
  if (_bomOf(head) != null) return false;
  if (!head.contains(0)) return false;
  if (fileLength.isOdd) return true;
  final even = Uint8List.sublistView(head, 0, head.length & ~1);
  return _utf16Guess(even, even.length) == null;
}

/// BOM 없는 UTF-16 으로 보이면 그 바이트 순서. 앞부분 [head] 바이트를 두 순서로 읽어, 글자의 95% 이상이 글에 쓰이는
/// 글자인 쪽을 고른다. 둘 다 그러면 U+xx00 모양(아래 바이트가 0)이 적은 쪽이다: ASCII 를 거꾸로 읽으면 언제나 그
/// 모양(예: 'e' → U+6500, 한자로 그럴듯하다)이 되지만, 실제 한글·한자에서는 256 자에 하나꼴이다. 길이가 홀수면 UTF-16 이 아니다.
TextEncoding? _utf16Guess(Uint8List bytes, int head) {
  if (bytes.length.isOdd || bytes.length < 2) return null;
  final pairs = head ~/ 2;
  var le = 0, be = 0, leSwapped = 0, beSwapped = 0;
  for (var i = 0; i + 1 < pairs * 2; i += 2) {
    final l = bytes[i] | (bytes[i + 1] << 8), b = (bytes[i] << 8) | bytes[i + 1];
    if (_plausibleUnit(l)) le++;
    if (_plausibleUnit(b)) be++;
    if (l > 0xFF && l & 0xFF == 0) leSwapped++;
    if (b > 0xFF && b & 0xFF == 0) beSwapped++;
  }
  final leOk = le >= pairs * 0.95, beOk = be >= pairs * 0.95;
  if (leOk && beOk) {
    if (leSwapped == beSwapped) return null;
    return leSwapped < beSwapped ? TextEncoding.utf16le : TextEncoding.utf16be;
  }
  if (leOk) return TextEncoding.utf16le;
  if (beOk) return TextEncoding.utf16be;
  return null;
}

/// 글에 흔히 쓰이는 UTF-16 단위: 공백·줄끝, 라틴, 그리스·키릴, 자모, 구두점·기호·화살표·상자, CJK 기호·가나,
/// 한자, 한글, 전각, 서로게이트(이모지 등).
bool _plausibleUnit(int u) =>
    u == 0x09 ||
    u == 0x0A ||
    u == 0x0D ||
    (u >= 0x20 && u <= 0x7E) ||
    (u >= 0xA0 && u <= 0x24F) ||
    (u >= 0x370 && u <= 0x4FF) ||
    (u >= 0x1100 && u <= 0x11FF) ||
    (u >= 0x2000 && u <= 0x2BFF) ||
    (u >= 0x3000 && u <= 0x33FF) ||
    (u >= 0x4E00 && u <= 0x9FFF) ||
    (u >= 0xAC00 && u <= 0xD7A3) ||
    (u >= 0xD800 && u <= 0xDFFF) ||
    (u >= 0xFF00 && u <= 0xFFEF);

enum _Ambiguity { none, unsure, korean }

/// 올바른 UTF-8 이 한국어 CP949 로도 읽히는가. CP949 한글의 첫 바이트 C2–C8 과 둘째 바이트 A1–BF 는 UTF-8 의
/// 2바이트 글자(U+00A1–U+023F)와 같다 — 짧은 글이나 한글이 몇 자뿐인 코드에서 생긴다 (`홍` = C8 AB = `ȫ`).
///
/// - UTF-8 로 읽은 글에 실제 글에 거의 없는 글자(라틴 확장 B U+0180–U+024F, C1 제어 문자)가 있으면 한국어로 본다.
/// - 그 밖에 2바이트 글자가 16개 이하면 UTF-8 로 두되 확신 없음 — 상태 줄에서 CP949 로 다시 열 수 있다.
///   그보다 많으면 CP949 한글이 우연히 모두 그 범위에 들 확률은 무시할 만하다 (글자마다 약 5%).
_Ambiguity _alsoKorean(Uint8List bytes, String utf) {
  // 바이트 수와 글자 수가 같으면 모두 ASCII 다 (큰 ASCII 파일을 다시 훑지 않는다).
  if (utf.length == bytes.length) return _Ambiguity.none;
  var twoByte = 0;
  var rare = false;
  for (var i = 0; i < utf.length; i++) {
    final u = utf.codeUnitAt(i);
    if (u < 0x80) continue;
    if (u >= 0x800) return _Ambiguity.none; // 3바이트 이상: CP949 한글 바이트로는 만들 수 없는 모양이 섞였다
    if (++twoByte > 16) return _Ambiguity.none;
    if (u <= 0x9F || u >= 0x180) rare = true;
  }
  if (twoByte == 0) return _Ambiguity.none;
  if (cp949Decode(bytes) == null) return _Ambiguity.none;
  final p = cp949Profile(bytes);
  if (p.hangul == 0 || p.hangul < p.pairs * 0.9) return _Ambiguity.none;
  return rare ? _Ambiguity.korean : _Ambiguity.unsure;
}

String? _decodeAs(Uint8List bytes, TextEncoding encoding, int start) {
  switch (encoding) {
    case TextEncoding.utf8:
      try {
        return const Utf8Decoder().convert(bytes, start);
      } on FormatException {
        return null;
      }
    case TextEncoding.utf16le:
    case TextEncoding.utf16be:
      if ((bytes.length - start).isOdd) return null;
      final units = Uint16List((bytes.length - start) ~/ 2);
      final le = encoding == TextEncoding.utf16le;
      for (var i = 0, j = start; i < units.length; i++, j += 2) {
        units[i] = le ? bytes[j] | (bytes[j + 1] << 8) : (bytes[j] << 8) | bytes[j + 1];
      }
      return String.fromCharCodes(units);
    case TextEncoding.cp949:
      return cp949Decode(bytes, start);
    default:
      return _legacy(encoding).decode(bytes, start);
  }
}

LegacyCodec _legacy(TextEncoding encoding) => switch (encoding) {
  TextEncoding.shiftJis => DoubleByteCodec.shiftJis,
  TextEncoding.gbk => DoubleByteCodec.gbk,
  TextEncoding.big5 => DoubleByteCodec.big5,
  _ => SingleByteCodec.windows(encoding.windowsPage ?? (throw ArgumentError.value(encoding))),
};

/// 되돌릴 수 없는 보기용 해석.
String _fallback(Uint8List bytes) => const Utf8Decoder(allowMalformed: true).convert(bytes);

/// 줄끝을 세고 LF 로 정리한다. 클립보드처럼 바이트 없이 들어온 글에도 쓴다.
({String text, LineStats lines}) normalizeLineEndings(String text) {
  var lf = 0, crlf = 0, cr = 0, longest = 0, lineStart = 0;
  final length = text.length;
  for (var i = 0; i < length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == 0x0A) {
      lf++;
    } else if (unit == 0x0D) {
      if (i + 1 < length && text.codeUnitAt(i + 1) == 0x0A) {
        crlf++;
        if (i - lineStart > longest) longest = i - lineStart;
        i++;
        lineStart = i + 1;
        continue;
      }
      cr++;
    } else {
      continue;
    }
    if (i - lineStart > longest) longest = i - lineStart;
    lineStart = i + 1;
  }
  if (length - lineStart > longest) longest = length - lineStart;
  final stats = LineStats(lf: lf, crlf: crlf, cr: cr, longestLine: longest);

  var normalized = text;
  if (crlf > 0) normalized = normalized.replaceAll('\r\n', '\n');
  if (cr > 0) normalized = normalized.replaceAll('\r', '\n');
  return (text: normalized, lines: stats);
}

DecodedText _finish(_Decoded d, LineEnding defaultLineEnding) {
  final (:text, lines: stats) = normalizeLineEndings(d.text);
  return DecodedText(
    text: text,
    format: TextFormat(encoding: d.encoding, bom: d.bom, lineEnding: stats.dominant ?? defaultLineEnding),
    lines: stats,
    confident: d.confident,
    problem: d.problem,
  );
}

/// 인코딩 결과. 표현할 수 없는 글자가 있으면 [bytes] 가 null 이고 [failedAt] 이 그 위치다.
class EncodeResult {
  const EncodeResult._(this.bytes, this.failedAt);

  final Uint8List? bytes;

  /// LF 글 안의 UTF-16 위치. 성공하면 -1.
  final int failedAt;

  bool get ok => bytes != null;
}

/// LF 로 정리된 [text] 를 [format] 으로 바꾼다. 글은 바꾸지 않는다: 표현할 수 없는 글자가 있으면 실패한다.
EncodeResult encodeText(String text, TextFormat format) {
  switch (format.encoding) {
    case TextEncoding.utf8:
      final lone = _loneSurrogate(text);
      if (lone >= 0) return EncodeResult._(null, lone);
      final body = _expandLineEndings(const Utf8Encoder().convert(text), format.lineEnding);
      return EncodeResult._(format.bom ? _prepend(const [0xEF, 0xBB, 0xBF], body) : body, -1);
    case TextEncoding.cp949:
      final r = cp949Encode(text);
      if (r.bytes == null) return EncodeResult._(null, r.failedAt);
      return EncodeResult._(_expandLineEndings(r.bytes!, format.lineEnding), -1);
    case TextEncoding.utf16le:
    case TextEncoding.utf16be:
      return EncodeResult._(_encodeUtf16(text, format), -1);
    default:
      final r = _legacy(format.encoding).encode(text);
      if (r.bytes == null) return EncodeResult._(null, r.failedAt);
      return EncodeResult._(_expandLineEndings(r.bytes!, format.lineEnding), -1);
  }
}

/// UTF-8·CP949·그 밖의 코드 페이지에서 0x0A 바이트는 줄바꿈으로만 나온다(2바이트 글자의 뒤 바이트는 0x40 이상) —
/// 바이트에서 바로 바꾼다.
Uint8List _expandLineEndings(Uint8List bytes, LineEnding ending) {
  switch (ending) {
    case LineEnding.lf:
      return bytes;
    case LineEnding.cr:
      for (var i = 0; i < bytes.length; i++) {
        if (bytes[i] == 0x0A) bytes[i] = 0x0D;
      }
      return bytes;
    case LineEnding.crlf:
      var count = 0;
      for (final b in bytes) {
        if (b == 0x0A) count++;
      }
      if (count == 0) return bytes;
      final out = Uint8List(bytes.length + count);
      var n = 0;
      for (final b in bytes) {
        if (b == 0x0A) out[n++] = 0x0D;
        out[n++] = b;
      }
      return out;
  }
}

Uint8List _encodeUtf16(String text, TextFormat format) {
  final le = format.encoding == TextEncoding.utf16le;
  final ending = format.lineEnding.chars;
  var lineBreaks = 0;
  if (ending.length == 2) {
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 0x0A) lineBreaks++;
    }
  }
  final out = Uint8List((text.length + lineBreaks + (format.bom ? 1 : 0)) * 2);
  var n = 0;
  void put(int unit) {
    if (le) {
      out[n++] = unit & 0xFF;
      out[n++] = unit >> 8;
    } else {
      out[n++] = unit >> 8;
      out[n++] = unit & 0xFF;
    }
  }

  if (format.bom) put(0xFEFF);
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == 0x0A) {
      for (var k = 0; k < ending.length; k++) {
        put(ending.codeUnitAt(k));
      }
    } else {
      put(unit);
    }
  }
  return out;
}

Uint8List _prepend(List<int> head, Uint8List body) {
  final out = Uint8List(head.length + body.length);
  out.setAll(0, head);
  out.setAll(head.length, body);
  return out;
}

/// 짝이 없는 서로게이트의 위치, 없으면 -1. Dart 의 UTF-8 인코더는 이것을 조용히 U+FFFD 로 바꾼다.
int _loneSurrogate(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit < 0xD800 || unit > 0xDFFF) continue;
    if (unit <= 0xDBFF && i + 1 < text.length) {
      final next = text.codeUnitAt(i + 1);
      if (next >= 0xDC00 && next <= 0xDFFF) {
        i++;
        continue;
      }
    }
    return i;
  }
  return -1;
}

/// [offset] (UTF-16) 의 0부터 센 줄·열. 저장 실패 위치를 알릴 때 쓴다.
({int line, int column}) lineColumnAt(String text, int offset) {
  var line = 0, lineStart = 0;
  for (var i = 0; i < offset && i < text.length; i++) {
    if (text.codeUnitAt(i) == 0x0A) {
      line++;
      lineStart = i + 1;
    }
  }
  return (line: line, column: offset - lineStart);
}
