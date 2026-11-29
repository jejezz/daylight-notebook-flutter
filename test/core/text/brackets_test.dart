import 'package:daylight_notebook/core/text/brackets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BracketPair? m(String text, int line, int column, {int maxChars = 200000}) {
    final lines = text.split('\n');
    return matchBracket(lines.length, (i) => lines[i], line, column, maxChars: maxChars);
  }

  test('the bracket before the cursor first, else the one after', () {
    expect(m('f(a)', 0, 2), const BracketPair(0, 1, 0, 3), reason: 'before: (');
    expect(m('f(a)', 0, 1), const BracketPair(0, 1, 0, 3), reason: 'after: (');
    expect(m('f(a)', 0, 4), const BracketPair(0, 1, 0, 3), reason: 'before: )');
    expect(m('abc', 0, 1), isNull);
  });

  test('nesting and kinds across lines', () {
    const src = 'if (a[0]) {\n  b(c[{}]);\n}';
    expect(m(src, 0, 11), const BracketPair(0, 10, 2, 0));
    expect(m(src, 2, 1), const BracketPair(0, 10, 2, 0));
    expect(m(src, 1, 5), const BracketPair(1, 5, 1, 8), reason: '[ … ] with {} inside');
    expect(m(src, 0, 4), const BracketPair(0, 3, 0, 8));
  });

  test('unmatched and out of reach give null', () {
    expect(m('(()', 0, 0), isNull);
    expect(m('${'(' * 1}${'x' * 100})', 0, 0, maxChars: 50), isNull);
    expect(m('a', 5, 0), isNull);
  });

  test('preferAfter looks at the character after the cursor first', () {
    final lines = ['[b])'];
    // 커서가 ] 와 ) 사이: 앞은 ], 뒤는 ).
    expect(matchBracket(1, (i) => lines[i], 0, 3), const BracketPair(0, 0, 0, 2));
    expect(matchBracket(1, (i) => lines[i], 0, 3, preferAfter: true), isNull, reason: ') has no partner here');
  });
}
