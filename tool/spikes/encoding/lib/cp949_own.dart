// Prototype of an in-app CP949 codec: strict decoding, and encoding that reports
// the first character it cannot represent instead of dropping or replacing it.

import 'dart:convert';
import 'dart:typed_data';

import 'cp949_table.dart';

final Uint16List _decode = base64.decode(cp949TableBase64).buffer.asUint16List();

final Uint16List _encode = () {
  final table = Uint16List(0x10000);
  for (var i = 0; i < _decode.length; i++) {
    final unit = _decode[i];
    if (unit != 0 && table[unit] == 0) {
      table[unit] = ((0x81 + i ~/ 190) << 8) | (0x41 + i % 190);
    }
  }
  return table;
}();

/// Returns null when [bytes] is not valid CP949.
String? cp949Decode(Uint8List bytes) {
  final out = Uint16List(bytes.length);
  var n = 0;
  final length = bytes.length;
  final table = _decode;
  for (var i = 0; i < length; i++) {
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

class Cp949EncodeResult {
  Cp949EncodeResult(this.bytes, this.failedAt);

  /// Null when a character could not be encoded.
  final Uint8List? bytes;

  /// UTF-16 offset of the first character that CP949 cannot represent, or -1.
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
    if (code == 0) return Cp949EncodeResult(null, i);
    out[n++] = code >> 8;
    out[n++] = code & 0xFF;
  }
  return Cp949EncodeResult(Uint8List.sublistView(out, 0, n), -1);
}
