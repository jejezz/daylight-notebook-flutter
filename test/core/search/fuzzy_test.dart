import 'package:daylight_notebook/core/search/fuzzy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('letters in order match, case-insensitive; others do not', () {
    expect(fuzzyMatch('srt', 'Sort Lines'), isNotNull);
    expect(fuzzyMatch('SL', 'sort lines'), isNotNull);
    expect(fuzzyMatch('tros', 'Sort Lines'), isNull);
    expect(fuzzyMatch('', 'anything')!.score, 0);
    expect(fuzzyMatch('save as', 'Save As…'), isNotNull, reason: 'spaces in the query are ignored');
  });

  test('positions point at the matched characters', () {
    expect(fuzzyMatch('sl', 'Sort Lines')!.positions, [0, 5]);
  });

  test('word starts and runs score higher than scattered letters', () {
    final starts = fuzzyMatch('sl', 'Sort Lines')!.score;
    final scattered = fuzzyMatch('sl', 'Unsorted Values Lines')!.score;
    expect(starts, greaterThan(scattered));
    expect(fuzzyMatch('sav', 'Save')!.score, greaterThan(fuzzyMatch('sav', 'Disable Ave')!.score));
    expect(
      fuzzyMatch('ln', 'lineNumber')!.score,
      greaterThan(fuzzyMatch('ln', 'alien')!.score),
      reason: 'camelCase start',
    );
  });

  test('Korean: syllables and initial consonants', () {
    expect(fuzzyMatch('정렬', '오름차순 정렬'), isNotNull);
    expect(fuzzyMatch('ㅈㄹ', '오름차순 정렬'), isNotNull);
    expect(fuzzyMatch('ㅇㄹㅊㅅ', '오름차순 정렬')!.positions, [0, 1, 2, 3]);
    expect(fuzzyMatch('ㄱ', '정렬'), isNull);
  });

  test('any of several names: the best, positions only for the first', () {
    final english = fuzzyMatchAny('sort', ['오름차순 정렬', 'Sort Ascending', 'edit.sortLines'])!;
    expect(english.positions, isEmpty);
    final korean = fuzzyMatchAny('정렬', ['오름차순 정렬', 'Sort Ascending'])!;
    expect(korean.positions, [5, 6]);
    expect(fuzzyMatchAny('zzz', ['a', 'b']), isNull);
  });
}
