// 그 밖의 인코딩 (FEATURES.md C-05): Shift-JIS(CP932)·GBK(CP936)·Big5(CP950) 와 Windows-1250~1258.
// 변환표는 tool/encoding/gen_legacy_tables.py 가 CPython 의 코덱으로 만든다 (legacy_tables.dart). 처음 쓸 때 푼다.
//
// CP949(cp949.dart)와 같은 규칙: 해석은 엄격하다(표에 없는 바이트 조합이 하나라도 있으면 null), 인코딩은 표현할 수 없는
// 첫 글자의 위치를 돌려준다 — 저장 전에 알리고 글을 버리지 않는다 (C-06). Windows-125x 는 모든 바이트가 글자다
// (정의되지 않은 바이트는 같은 번호의 C1 제어 문자, Windows 와 같다).

import 'dart:convert';
import 'dart:typed_data';

import 'legacy_tables.dart';

/// 인코딩 결과. 표현할 수 없는 글자가 있으면 [bytes] 가 null 이고 [failedAt] 이 그 UTF-16 위치다.
typedef LegacyEncodeResult = ({Uint8List? bytes, int failedAt});

abstract interface class LegacyCodec {
  String? decode(Uint8List bytes, [int start = 0]);
  LegacyEncodeResult encode(String text);
}

/// 2바이트 코드 페이지: 0x80 미만은 ASCII, 앞 바이트 0x81–0xFE 와 뒤 바이트 0x40–0xFE 의 짝, 그리고 한 바이트로 쓰는
/// 0x80 이상 글자(Shift-JIS 의 반각 가나, GBK 의 €).
class DoubleByteCodec implements LegacyCodec {
  DoubleByteCodec._(this._tableBase64, this._single, this._decodeOnly);

  static final shiftJis = DoubleByteCodec._(shiftJisTableBase64, shiftJisSingle, shiftJisDecodeOnly);
  static final gbk = DoubleByteCodec._(gbkTableBase64, gbkSingle, gbkDecodeOnly);
  static final big5 = DoubleByteCodec._(big5TableBase64, big5Single, big5DecodeOnly);

  static const _trails = 191;

  final String _tableBase64;
  final List<int> _single;
  final List<int> _decodeOnly;

  Uint16List? _decodeTable;
  Uint16List? _encodeTable;

  Uint16List get _decode => _decodeTable ??= Uint16List.fromList(base64.decode(_tableBase64).buffer.asUint16List());

  /// 글자 → 바이트. 0x100 미만이면 한 바이트, 그 이상이면 앞·뒤 바이트.
  Uint16List get _encode => _encodeTable ??= () {
    final table = Uint16List(0x10000);
    final skip = _decodeOnly.toSet();
    final decode = _decode;
    for (var i = 0; i < decode.length; i++) {
      final unit = decode[i];
      if (unit == 0 || skip.contains(i) || table[unit] != 0) continue;
      table[unit] = ((0x81 + i ~/ _trails) << 8) | (0x40 + i % _trails);
    }
    for (var b = 0; b < 0x80; b++) {
      final unit = _single[b];
      if (unit != 0) table[unit] = 0x80 + b;
    }
    return table;
  }();

  @override
  String? decode(Uint8List bytes, [int start = 0]) {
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
      final single = _single[b - 0x80];
      if (single != 0) {
        out[n++] = single;
        continue;
      }
      if (b < 0x81 || b > 0xFE || i + 1 >= length) return null;
      final t = bytes[++i];
      if (t < 0x40 || t > 0xFE) return null;
      final unit = table[(b - 0x81) * _trails + (t - 0x40)];
      if (unit == 0) return null;
      out[n++] = unit;
    }
    return String.fromCharCodes(out, 0, n);
  }

  @override
  LegacyEncodeResult encode(String text) {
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
      if (code == 0) return (bytes: null, failedAt: i);
      if (code < 0x100) {
        out[n++] = code;
      } else {
        out[n++] = code >> 8;
        out[n++] = code & 0xFF;
      }
    }
    return (bytes: Uint8List.sublistView(out, 0, n), failedAt: -1);
  }
}

/// Windows-125x: 0x80–0xFF 의 128자.
class SingleByteCodec implements LegacyCodec {
  SingleByteCodec._(this._chars);

  static final _byPage = <int, SingleByteCodec>{};

  /// [page] 는 1250–1258.
  static SingleByteCodec windows(int page) =>
      _byPage[page] ??= SingleByteCodec._(windowsSingleByte[page] ?? (throw ArgumentError.value(page)));

  final List<int> _chars;
  Map<int, int>? _encodeMap;

  @override
  String decode(Uint8List bytes, [int start = 0]) {
    final out = Uint16List(bytes.length - start);
    for (var i = start; i < bytes.length; i++) {
      final b = bytes[i];
      out[i - start] = b < 0x80 ? b : _chars[b - 0x80];
    }
    return String.fromCharCodes(out);
  }

  @override
  LegacyEncodeResult encode(String text) {
    final map = _encodeMap ??= {for (var b = 0; b < 0x80; b++) _chars[b]: 0x80 + b};
    final out = Uint8List(text.length);
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit < 0x80) {
        out[i] = unit;
        continue;
      }
      final b = map[unit];
      if (b == null) return (bytes: null, failedAt: i);
      out[i] = b;
    }
    return (bytes: out, failedAt: -1);
  }
}
