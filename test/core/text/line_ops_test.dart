import 'package:daylight_notebook/core/text/line_ops.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('line ops', () {
    List<String> op(LineOp o, String text) => applyLineOp(o, text.split('\n'));

    test('sorting is stable; Korean follows 가나다 order', () {
      expect(op(LineOp.sortAscending, 'b\na\nB\n다\n가'), ['B', 'a', 'b', '가', '다']);
      expect(op(LineOp.sortDescending, 'b\na\nc'), ['c', 'b', 'a']);
      expect(op(LineOp.sortIgnoreCase, 'b\nB\na\nA'), ['a', 'A', 'b', 'B']);
    });

    test('duplicates, empty lines and trailing spaces', () {
      expect(op(LineOp.removeDuplicates, 'a\nb\na\n\nb\n'), ['a', 'b', '']);
      expect(op(LineOp.removeEmpty, 'a\n\n  \t\nb'), ['a', 'b']);
      expect(op(LineOp.trimTrailing, 'a  \nb\t\n  c '), ['a', 'b', '  c']);
    });

    test('join trims the joined lines and skips blank ones; duplicate repeats the block', () {
      expect(op(LineOp.join, 'one  \n   two\n\n three'), ['one two three']);
      expect(op(LineOp.join, 'only'), ['only']);
      expect(op(LineOp.duplicate, 'a\nb'), ['a', 'b', 'a', 'b']);
    });
  });

  group('case', () {
    test('upper, lower, title; Korean is left alone', () {
      expect(changeCase(TextCase.upper, 'abc 한글'), 'ABC 한글');
      expect(changeCase(TextCase.lower, 'ABC 한글'), 'abc 한글');
      expect(changeCase(TextCase.title, 'hELLO wide  world'), 'Hello Wide  World');
    });

    test('words split at separators and case boundaries, acronyms kept together', () {
      expect(splitWords('parseHTTPRequest'), ['parse', 'HTTP', 'Request']);
      expect(splitWords('user_id-value.name'), ['user', 'id', 'value', 'name']);
      expect(splitWords('utf8Decode'), ['utf8', 'Decode']);
      expect(splitWords('SCREAMING_CASE'), ['SCREAMING', 'CASE']);
    });

    test('naming conventions, per line, keeping surrounding spaces', () {
      const src = 'parse HTTP request';
      expect(changeCase(TextCase.camel, src), 'parseHttpRequest');
      expect(changeCase(TextCase.pascal, 'user_id'), 'UserId');
      expect(changeCase(TextCase.snake, 'parseHTTPRequest'), 'parse_http_request');
      expect(changeCase(TextCase.kebab, 'ParseRequest'), 'parse-request');
      expect(changeCase(TextCase.constant, 'maxValue'), 'MAX_VALUE');
      expect(changeCase(TextCase.snake, '  fooBar\nbazQux  '), '  foo_bar\nbaz_qux  ');
      expect(changeCase(TextCase.camel, '   '), '   ');
    });
  });
}
