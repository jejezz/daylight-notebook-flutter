// CP949 변환기. tool/spikes/encoding/lib/cp949_own.dart 에서 옮겨 왔다 (docs/spikes/encoding.md).
// 달라진 곳: 변환표에 Windows 의 사용자 정의 영역 188자가 들어갔다 (cp949_table.dart),
// 표를 처음 쓸 때 만든다, 인코딩 실패 위치를 실패 결과로 돌려준다.
//
// 해석은 엄격하다: 표에 없는 바이트 조합이 하나라도 있으면 null. 인코딩은 표현할 수 없는 글자를 버리거나
// 바꾸지 않고 그 위치를 알려 준다 — 저장 전에 사용자에게 알리기 위해서다 (FEATURES.md C-06).

import 'dart:convert';
import 'dart:typed_data';

import 'cp949_table.dart';

Uint16List? _decodeTable;
Uint16List? _encodeTable;

Uint16List get _decode => _decodeTable ??= base64.decode(cp949TableBase64).buffer.asUint16List();

Uint16List get _encode => _encodeTable ??= () {
  final decode = _decode;
  final table = Uint16List(0x10000);
  for (var i = 0; i < decode.length; i++) {
    final unit = decode[i];
    if (unit != 0 && table[unit] == 0) {
      table[unit] = ((0x81 + i ~/ 190) << 8) | (0x41 + i % 190);
    }
  }
  return table;
}();

/// [bytes] 가 올바른 CP949 가 아니면 null.
String? cp949Decode(Uint8List bytes, [int start = 0]) {
  final out = Uint16List(bytes.length - start);
  var n = 0;
  final length = bytes.length;
  final table = _decode;
  for (var i = start; i < length; i++) {
    final b = bytes[i];
    if (b < 0x80) {
      out[n++] = b;
      continue;
    }
    if (b < 0x81 || b > 0xFE || i + 1 >= length) return null;
    final t = bytes[++i];
    if (t < 0x41 || t > 0xFE) return null;
    final unit = table[(b - 0x81) * 190 + (t - 0x41)];
    if (unit == 0) return null;
    out[n++] = unit;
  }
  return String.fromCharCodes(out, 0, n);
}

/// 인코딩 결과. [bytes] 와 [failedAt] 중 하나만 의미가 있다.
class Cp949EncodeResult {
  const Cp949EncodeResult._(this.bytes, this.failedAt);

  /// 표현할 수 없는 글자가 있으면 null.
  final Uint8List? bytes;

  /// CP949 로 표현할 수 없는 첫 글자의 UTF-16 위치, 없으면 -1.
  final int failedAt;
}

Cp949EncodeResult cp949Encode(String text) {
  final length = text.length;
  final out = Uint8List(length * 2);
  var n = 0;
  final table = _encode;
  for (var i = 0; i < length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit < 0x80) {
      out[n++] = unit;
      continue;
    }
    final code = table[unit];
    if (code == 0) return Cp949EncodeResult._(null, i);
    out[n++] = code >> 8;
    out[n++] = code & 0xFF;
  }
  return Cp949EncodeResult._(Uint8List.sublistView(out, 0, n), -1);
}

/// 해석된 CP949 바이트 가운데 KS X 1001 한글·기호 비율로 한국어 글인지 본다.
/// GBK·Big5·악센트 있는 라틴 글자도 CP949 로는 대개 해석되기 때문에 해석 성공만으로는 부족하다.
/// 반환: (2바이트 글자 수, 한글 수, 기호 수). [bytes] 는 이미 cp949Decode 를 통과한 것이어야 한다.
({int pairs, int hangul, int symbols}) cp949Profile(Uint8List bytes, [int start = 0]) {
  var pairs = 0, hangul = 0, symbols = 0;
  for (var i = start; i < bytes.length; i++) {
    final b = bytes[i];
    if (b < 0x80) continue;
    final t = bytes[++i];
    pairs++;
    if (t >= 0xA1) {
      if (b >= 0xB0 && b <= 0xC8) hangul++;
      if (b >= 0xA1 && b <= 0xAC) symbols++;
    }
  }
  return (pairs: pairs, hangul: hangul, symbols: symbols);
}
