import 'package:daylight_notebook/core/text/brackets.dart';
import 'package:daylight_notebook/core/text/code_mask.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// [source] 의 `^` 앞에 커서를 두고(그 글자는 지운다) 짝 괄호를 찾아 `(줄:열, 줄:열)` 로.
  String? match(String language, String source) {
    final lines = source.split('\n');
    final line = lines.indexWhere((l) => l.contains('^'));
    final column = lines[line].indexOf('^');
    lines[line] = lines[line].replaceFirst('^', '');
    return matchBracket(
      lines.length,
      (i) => lines[i],
      line,
      column,
      preferAfter: true,
      marks: syntaxMarksFor(language),
    )?.toString();
  }

  test('brackets inside strings and comments are not counted', () {
    expect(match('dart', '^{ var s = "}"; }'), '(0:0, 0:15)');
    expect(match('dart', "^( '(((' )"), '(0:0, 0:8)');
    expect(match('dart', '^{\n  // }\n  /* }\n  } */\n}'), '(0:0, 4:0)');
    expect(match('python', '^(a,  # )\n b)'), '(0:0, 1:2)');
    expect(match('sql', "^( '--)' -- )\n)"), '(0:0, 1:0)');
  });

  test('searching backwards skips them too', () {
    expect(match('javascript', 'f("(", /* ( */ x^)'), '(0:1, 0:16)');
    expect(match('dart', "s = '''\n}\n''';\nif (a) { b(\"{\"); ^}"), '(3:7, 3:17)');
  });

  test('an escaped quote does not end the string', () {
    expect(match('javascript', r'^( "\")" )'), '(0:0, 0:8)');
  });

  test('a one-line string ends with its line', () {
    expect(match('cpp', '^{\n  s = "abc\n}'), '(0:0, 2:0)');
  });

  test('a bracket inside a string or comment matches the plain way', () {
    expect(match('dart', 'x = "^(a)";'), '(0:5, 0:7)');
    expect(match('dart', '// ^[ x ]'), '(0:3, 0:7)');
  });

  test('hash is a comment in shell only after a space', () {
    expect(match('bash', r'n=$^{#name}'), '(0:3, 0:9)');
    expect(match('bash', '^( x # )\n)'), '(0:0, 1:0)');
  });

  test('plain text and Markdown count every bracket', () {
    expect(syntaxMarksFor('plain'), isNull);
    expect(syntaxMarksFor('markdown'), isNull);
    expect(match('markdown', '^( ")" )'), '(0:0, 0:3)');
  });

  test('only the lines near the cursor are read', () {
    final lines = ['/*', ...List.filled(CodeMask.window + 5, '('), 'x'];
    var read = 0;
    final mask = CodeMask(syntaxMarksFor('dart')!, (i) {
      read++;
      return lines[i];
    }, lines.length - 1);
    expect(mask.covers(lines.length - 2, 0), isFalse, reason: '멀리 앞에서 연 주석은 보지 않는다');
    expect(read, lessThanOrEqualTo(CodeMask.window + 1));
    expect(mask.covers(0, 0), isFalse);
  });
}
