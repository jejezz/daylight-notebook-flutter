import 'package:daylight_notebook/core/search/search_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> all(SearchQuery q, String text) => [for (final m in q.compile().allMatches(text)) m[0]!];

  group('query', () {
    test('plain text is literal; case is ignored unless asked', () {
      expect(all(const SearchQuery('a.b'), 'a.b axb A.B'), ['a.b', 'A.B']);
      expect(all(const SearchQuery('a.b', caseSensitive: true), 'a.b A.B'), ['a.b']);
      expect(all(const SearchQuery(r'$(x)'), r'cost $(x) and $x'), [r'$(x)']);
    });

    test('regex, with ^ and \$ per line', () {
      expect(all(const SearchQuery(r'^\w+', regex: true), 'one two\nthree'), ['one', 'three']);
      expect(all(const SearchQuery(r'a\-b', regex: true), 'a-b'), ['a-b'], reason: r'\- must be accepted');
    });

    test('whole word: Latin, Korean, and next to punctuation', () {
      expect(all(const SearchQuery('cat', wholeWord: true), 'cat concat cat_x (cat) cats Cat'), ['cat', 'cat', 'Cat']);
      expect(all(const SearchQuery('함수', wholeWord: true), '함수 함수를 (함수) 새함수'), ['함수', '함수']);
      expect(all(const SearchQuery('a|b', regex: true, wholeWord: true), 'a ab b'), ['a', 'b']);
    });

    test(r'regex \w, \W, \b and \B count Korean as word characters (like Notepad++)', () {
      expect(all(const SearchQuery(r'\w+', regex: true), '이름=홍길동, name_1'), ['이름', '홍길동', 'name_1']);
      expect(all(const SearchQuery(r'\W+', regex: true), '한글, 글'), [', ']);
      expect(all(const SearchQuery(r'\b함수\b', regex: true), '함수 함수를 (함수)'), ['함수', '함수']);
      expect(all(const SearchQuery(r'함\B', regex: true), '함수 함'), ['함']);
      expect(all(const SearchQuery(r'[\w.]+', regex: true), '파일.txt 다음'), ['파일.txt', '다음']);
      expect(all(const SearchQuery(r'(\w+)=(\w+)', regex: true), 'é=ü 가=나'), ['é=ü', '가=나']);
    });

    test(r'escaped backslashes, \b in a class and other escapes are left alone', () {
      expect(widenWordClasses(r'\\w'), r'\\w');
      expect(widenWordClasses(r'[\b]'), r'[\b]');
      expect(widenWordClasses(r'\d\s\.\n'), r'\d\s\.\n');
      expect(widenWordClasses('plain'), 'plain');
      expect(all(const SearchQuery(r'a\\w', regex: true), r'a\w aw'), [r'a\w']);
      expect(all(const SearchQuery(r'\d+', regex: true), '12 일 3'), ['12', '3']);
    });

    test('a broken regex reports its error', () {
      expect(const SearchQuery('(', regex: true).error, isNotNull);
      expect(const SearchQuery('(').error, isNull, reason: 'plain text never fails');
      expect(const SearchQuery('(a)', regex: true).error, isNull);
    });

    test('round-trips for the isolate', () {
      const q = SearchQuery('x', caseSensitive: true, regex: true, wholeWord: true);
      expect(SearchQuery.fromJson(q.toJson()), q);
    });
  });

  group('replacement', () {
    String rep(String pattern, String text, String template) =>
        replaceAllIn(text, RegExp(pattern), template, regex: true).$1;

    test('groups, whole match, dollar and escapes', () {
      expect(rep(r'(\w+)=(\w+)', 'a=1 b=2', r'$2=$1'), '1=a 2=b');
      expect(rep(r'\d+', 'x 42', r'[$&]'), 'x [42]');
      expect(rep(r'\d+', 'x 42', r'$0$$'), r'x 42$');
      expect(rep(r', ', 'a, b, c', r'\n'), 'a\nb\nc');
      expect(rep(r'x', 'x', r'\t\\'), '\t\\');
    });

    test(r'$10 is group 10 only if it exists, else $1 then 0; missing groups are empty', () {
      expect(rep(r'(a)', 'a', r'$10'), 'a0');
      expect(rep(r'(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)', 'abcdefghij', r'$10$1'), 'ja');
      expect(rep(r'(a)', 'a', r'[$3]'), '[]');
    });

    test('plain mode is literal and counts replacements', () {
      final (out, n) = replaceAllIn('a.b a.b', const SearchQuery('a.b').compile(), r'$1\n', regex: false);
      expect((out, n), (r'$1\n $1\n', 2));
    });
  });
}
