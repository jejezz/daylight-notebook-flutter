import 'package:daylight_notebook/core/search/text_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// 결과를 비교하기 쉬운 글로: "줄:미리보기:[(시작, 길이)…]".
List<String> show(List<LineHit> hits) => [for (final h in hits) '${h.line}:${h.preview}:${h.spans}'];

void main() {
  test('matches grouped by line with columns', () {
    final (hits, n, truncated) = findInText('foo bar\nno\nbar foo foo\n', RegExp('foo'));
    expect((n, truncated), (3, false));
    expect(show(hits), ['0:foo bar:[(0, 3)]', '2:bar foo foo:[(4, 3), (8, 3)]']);
  });

  test('a match across lines is listed on its first line, cut at the line end', () {
    final (hits, _, _) = findInText('ab\ncd', RegExp(r'b\nc'));
    expect(show(hits), ['0:ab:[(1, 1)]']);
  });

  test('empty matches are skipped', () {
    final (hits, n, _) = findInText('a\nb', RegExp(r'^', multiLine: true));
    expect(hits, isEmpty);
    expect(n, 0);
  });

  test('a long line shows only the part around the first match', () {
    final line = '${'x' * 1000}NEEDLE${'y' * 1000}';
    final (hits, _, _) = findInText(line, RegExp('NEEDLE'));
    final h = hits.single;
    expect(h.preview.length, 300);
    expect(h.previewStart, 1000 - 60);
    final at = h.spans.single.$1 - h.previewStart;
    expect(h.preview.substring(at, at + 6), 'NEEDLE');
  });

  test('stops at the limit', () {
    final (hits, n, truncated) = findInText('a a a a', RegExp('a'), limit: 2);
    expect((n, truncated, hits.single.spans.length), (2, true, 2));
  });

  test('many matches in many lines stay linear', () {
    final text = List.generate(100000, (i) => 'line $i has value and value').join('\n');
    final watch = Stopwatch()..start();
    final (hits, n, _) = findInText(text, RegExp('value'), limit: 1000000);
    expect((hits.length, n, hits.last.line), (100000, 200000, 99999));
    expect(watch.elapsedMilliseconds, lessThan(2000));
  });

  test('round-trips for the isolate', () {
    const h = LineHit(line: 3, preview: 'abc', previewStart: 7, spans: [(8, 1), (9, 1)]);
    expect(show([LineHit.fromJson(h.toJson())]), show([h]));
    expect(LineHit.fromJson(h.toJson()).previewStart, 7);
  });
}
