import 'package:daylight_notebook/core/text/csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quoted cells keep delimiters, line breaks and doubled quotes', () {
    final t = parseCsv('a,b,c\n1,"x, y","say ""hi"""\n2,"two\nlines",\n', delimiter: ',');
    expect(t.rows, [
      ['a', 'b', 'c'],
      ['1', 'x, y', 'say "hi"'],
      ['2', 'two\nlines', ''],
    ]);
    expect(t.columnCount, 3);
    expect(t.unclosedQuoteRow, isNull);
  });

  test('rows may be short; a final newline is not a row; an unclosed quote is reported', () {
    expect(parseCsv('a,b\n1\n', delimiter: ',').rows, [
      ['a', 'b'],
      ['1'],
    ]);
    final t = parseCsv('a,b\n1,"open\n2,3', delimiter: ',');
    expect(t.unclosedQuoteRow, 1);
    expect(t.rows.last, ['1', 'open\n2,3']);
  });

  test('delimiter detection: comma, semicolon (European Excel), tab, pipe', () {
    expect(detectDelimiter('a,b,c\n1,2,3\n'), ',');
    expect(detectDelimiter('name;price\napple;1,50\npear;2,00\n'), ';');
    expect(detectDelimiter('a\tb\n1\t2\n'), '\t');
    expect(detectDelimiter('a|b|c\n1|2|3\n'), '|');
    expect(detectDelimiter('"x,y";z\n"1,2";3\n'), ';', reason: 'commas inside quotes do not count');
    expect(detectDelimiter('a,b\n1,2', preferTab: true), ',', reason: 'no tabs, so not tab');
    expect(detectDelimiter('', preferTab: true), '\t');
  });

  test('cells compare as numbers when both are, else as text; empty last', () {
    expect(compareCells('9', '10'), lessThan(0));
    expect(compareCells('-1.5', '2'), lessThan(0));
    expect(compareCells('apple', 'Banana'), lessThan(0));
    expect(compareCells('', 'a'), greaterThan(0));
  });
}
