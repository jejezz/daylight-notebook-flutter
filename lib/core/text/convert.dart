// 변환 도구 (FEATURES.md E-10): Base64·URL 인코딩과 해석, 해시, 타임스탬프. Flutter 에 의존하지 않는다.
// 글은 UTF-8 바이트로 다룬다. 해시의 입력은 편집기의 글(줄끝 LF)이라 파일의 해시와 다를 수 있다.

import 'dart:convert';

import 'package:crypto/crypto.dart';

enum TextConversion { base64Encode, base64Decode, urlEncode, urlDecode, timestampToDate, dateToTimestamp }

enum ConversionProblem { notBase64, notUtf8, notUrl, notTimestamp, notDate }

class ConversionException implements Exception {
  const ConversionException(this.problem);

  final ConversionProblem problem;

  @override
  String toString() => 'ConversionException(${problem.name})';
}

/// [input] 을 바꾼다. 바꿀 수 없으면 [ConversionException].
String convertText(TextConversion conversion, String input) => switch (conversion) {
  TextConversion.base64Encode => base64.encode(utf8.encode(input)),
  TextConversion.base64Decode => _base64Decode(input),
  TextConversion.urlEncode => Uri.encodeComponent(input),
  TextConversion.urlDecode => _urlDecode(input),
  TextConversion.timestampToDate => _toDate(input.trim()),
  TextConversion.dateToTimestamp => _toTimestamp(input.trim()),
};

/// 줄바꿈·빈칸, 빠진 `=`, URL 용 글자(`-` `_`)를 받아들인다. 결과가 글(UTF-8)이 아니면 실패다.
String _base64Decode(String input) {
  var text = input.replaceAll(RegExp(r'\s'), '').replaceAll('-', '+').replaceAll('_', '/');
  if (!text.contains('=') && text.length % 4 > 1) text = text.padRight((text.length + 3) & ~3, '=');
  final List<int> bytes;
  try {
    bytes = base64.decode(text);
  } on FormatException {
    throw const ConversionException(ConversionProblem.notBase64);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    throw const ConversionException(ConversionProblem.notUtf8);
  }
}

String _urlDecode(String input) {
  try {
    return Uri.decodeComponent(input);
  } on ArgumentError {
    throw const ConversionException(ConversionProblem.notUrl);
  } on FormatException {
    throw const ConversionException(ConversionProblem.notUrl);
  }
}

/// 유닉스 시각(초 11자리까지, 밀리초 12–14자리, 마이크로초 15자리부터) → 이 컴퓨터 시간대의 `2026-11-30 17:15:00 +09:00`.
String _toDate(String input) {
  final number = RegExp(r'^-?\d+$').hasMatch(input) ? int.tryParse(input) : null;
  if (number == null) throw const ConversionException(ConversionProblem.notTimestamp);
  final digits = input.replaceFirst('-', '').length;
  final micros = digits <= 11
      ? number * 1000000
      : digits <= 14
      ? number * 1000
      : number;
  // DateTime 이 다룰 수 있는 범위 (서기 ±27만 년) 안이어야 한다.
  if (micros.abs() > 8640000000000000000 || (digits <= 11 && number.abs() > 8640000000000)) {
    throw const ConversionException(ConversionProblem.notTimestamp);
  }
  return formatDate(DateTime.fromMicrosecondsSinceEpoch(micros));
}

String formatDate(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  final offset = time.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final fraction = time.millisecond == 0 ? '' : '.${time.millisecond.toString().padLeft(3, '0')}';
  return '${time.year.toString().padLeft(4, '0')}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}:${two(time.second)}$fraction '
      '$sign${two(offset.inMinutes.abs() ~/ 60)}:${two(offset.inMinutes.abs() % 60)}';
}

/// `2026-11-30`, `2026-11-30 17:15:00`, ISO 8601, 끝에 `Z`·`+09:00` → 유닉스 초 (밀리초가 있으면 밀리초).
/// 시간대가 없으면 이 컴퓨터의 시간대다.
String _toTimestamp(String input) {
  final shape = RegExp(r'^\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?( ?([zZ]|[+-]\d{2}(:?\d{2})?))?)?$');
  final time = shape.hasMatch(input) ? DateTime.tryParse(input) : null;
  if (time == null || !_sameDate(input, time)) throw const ConversionException(ConversionProblem.notDate);
  final millis = time.millisecondsSinceEpoch;
  return millis % 1000 == 0 ? '${millis ~/ 1000}' : '$millis';
}

/// `2026-02-30` 처럼 없는 날짜는 DateTime 이 넘겨 계산한다: 거절한다.
bool _sameDate(String input, DateTime time) {
  final month = int.parse(input.substring(5, 7)), day = int.parse(input.substring(8, 10));
  if (month < 1 || month > 12) return false;
  final check = DateTime.utc(int.parse(input.substring(0, 4)), month, day);
  return check.month == month && check.day == day;
}

/// [input] (UTF-8) 의 해시들: (이름, 16진수).
List<(String, String)> hashesOf(String input) {
  final bytes = utf8.encode(input);
  return [
    ('MD5', md5.convert(bytes).toString()),
    ('SHA-1', sha1.convert(bytes).toString()),
    ('SHA-256', sha256.convert(bytes).toString()),
    ('SHA-512', sha512.convert(bytes).toString()),
  ];
}
