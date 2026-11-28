// Prototype encoding detector: BOM → UTF-16 without BOM → binary → UTF-8 → CP949.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'cp949_own.dart';

class Detection {
  const Detection(this.name, [this.confident = true]);

  /// utf-8, utf-8-bom, utf-16le(-bom), utf-16be(-bom), cp949, binary, other
  final String name;

  /// False: show it in the status bar and offer to reopen with another encoding.
  final bool confident;
}

Detection detectEncoding(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
    return const Detection('utf-8-bom');
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) return const Detection('utf-16le-bom');
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) return const Detection('utf-16be-bom');

  final head = min(bytes.length, 64 * 1024);
  var evenZero = 0, oddZero = 0;
  for (var i = 0; i < head; i++) {
    if (bytes[i] == 0) i.isEven ? evenZero++ : oddZero++;
  }
  if (evenZero + oddZero > 0) {
    final pairs = head ~/ 2;
    // Latin text in UTF-16 has a zero in one half of most pairs and none in the other.
    if (bytes.length.isEven && oddZero > pairs * 0.2 && evenZero < oddZero * 0.1) {
      return const Detection('utf-16le', false);
    }
    if (bytes.length.isEven && evenZero > pairs * 0.2 && oddZero < evenZero * 0.1) {
      return const Detection('utf-16be', false);
    }
    return const Detection('binary');
  }

  try {
    utf8.decode(bytes);
    return const Detection('utf-8');
  } on FormatException {
    // not UTF-8
  }

  if (cp949Decode(bytes) == null) return const Detection('other', false);
  // Valid CP949 is not enough: GBK, Big5 and accented Latin often are too.
  // Real Korean text is mostly KS X 1001 Hangul (lead B0–C8, trail A1–FE).
  var pairs = 0, hangul = 0, symbols = 0;
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    if (b < 0x80) continue;
    final t = bytes[++i];
    pairs++;
    if (t >= 0xA1) {
      if (b >= 0xB0 && b <= 0xC8) hangul++;
      if (b >= 0xA1 && b <= 0xAC) symbols++;
    }
  }
  final share = (hangul + symbols) / pairs;
  if (share >= 0.9 && hangul > 0) return Detection('cp949', pairs >= 4);
  if (share >= 0.6) return const Detection('cp949', false);
  return const Detection('other', false);
}
