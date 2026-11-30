import 'package:daylight_notebook/core/text/convert.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String run(TextConversion c, String s) => convertText(c, s);
  Matcher fails(ConversionProblem p) =>
      throwsA(isA<ConversionException>().having((e) => e.problem, 'problem', p));

  test('Base64 round trips Korean text and accepts spaces, missing padding and the URL alphabet', () {
    expect(run(TextConversion.base64Encode, '한글 abc'), '7ZWc6riAIGFiYw==');
    expect(run(TextConversion.base64Decode, '7ZWc6riAIGFiYw=='), '한글 abc');
    expect(run(TextConversion.base64Decode, ' 7ZWc6riA\n IGFiYw '), '한글 abc');
    expect(run(TextConversion.base64Decode, 'Pz8-Pw'), '??>?');
    expect(() => run(TextConversion.base64Decode, 'not base64!'), fails(ConversionProblem.notBase64));
    expect(() => run(TextConversion.base64Decode, '/w=='), fails(ConversionProblem.notUtf8));
  });

  test('URL encoding encodes everything a query value needs', () {
    expect(run(TextConversion.urlEncode, 'a b&c=한'), 'a%20b%26c%3D%ED%95%9C');
    expect(run(TextConversion.urlDecode, 'a%20b%26c%3D%ED%95%9C+x'), 'a b&c=한+x');
    expect(() => run(TextConversion.urlDecode, '%zz'), fails(ConversionProblem.notUrl));
    expect(() => run(TextConversion.urlDecode, '%FF'), fails(ConversionProblem.notUrl));
  });

  test('timestamps become local dates and back, in seconds or milliseconds', () {
    final at = DateTime.utc(2026, 11, 30, 8, 15, 27);
    final seconds = at.millisecondsSinceEpoch ~/ 1000;
    final date = run(TextConversion.timestampToDate, ' $seconds ');
    expect(date, formatDate(at.toLocal()));
    expect(date, matches(r'^2026-1[12]-\d\d \d\d:\d\d:27 [+-]\d\d:\d\d$'));
    expect(run(TextConversion.dateToTimestamp, date), '$seconds');

    final millis = '${seconds}250';
    final precise = run(TextConversion.timestampToDate, millis);
    expect(precise, contains(':27.250 '));
    expect(run(TextConversion.dateToTimestamp, precise), millis);
    expect(run(TextConversion.timestampToDate, '${millis}000'), precise, reason: 'microseconds');
  });

  test('dates are read as ISO 8601 with or without a zone', () {
    expect(run(TextConversion.dateToTimestamp, '1970-01-02T00:00:00Z'), '86400');
    expect(run(TextConversion.dateToTimestamp, '1970-01-01 09:00 +09:00'), '0');
    expect(
      run(TextConversion.dateToTimestamp, '2026-11-30'),
      '${DateTime(2026, 11, 30).millisecondsSinceEpoch ~/ 1000}',
    );
    for (final bad in ['tomorrow', '2026-02-30', '2026-13-01', '30/11/2026', '']) {
      expect(() => run(TextConversion.dateToTimestamp, bad), fails(ConversionProblem.notDate), reason: bad);
    }
    for (final bad in ['12.5', 'abc', '', '99999999999999999999999']) {
      expect(() => run(TextConversion.timestampToDate, bad), fails(ConversionProblem.notTimestamp), reason: bad);
    }
  });

  test('hashes are of the UTF-8 bytes', () {
    expect(Map.fromEntries([for (final (n, v) in hashesOf('abc')) MapEntry(n, v)]), {
      'MD5': '900150983cd24fb0d6963f7d28e17f72',
      'SHA-1': 'a9993e364706816aba3e25717850c26c9cd0d89d',
      'SHA-256': 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      'SHA-512':
          'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
          '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
    });
  });
}
