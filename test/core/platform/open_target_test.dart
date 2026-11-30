import 'package:daylight_notebook/core/platform/open_target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final files = {'/p/a.txt', r'C:\w\b.txt', '/p/odd:12', 'rel.md'};
  OpenTarget parse(String arg) => OpenTarget.parse(arg, exists: files.contains);

  test('file, file:line, file:line:column (1-based); a trailing colon is ignored', () {
    expect(parse('/p/a.txt'), const OpenTarget('/p/a.txt'));
    expect(parse('/p/a.txt:12'), const OpenTarget('/p/a.txt', line: 12));
    expect(parse('/p/a.txt:12:5'), const OpenTarget('/p/a.txt', line: 12, column: 5));
    expect(parse('/p/a.txt:12:5:'), const OpenTarget('/p/a.txt', line: 12, column: 5));
    expect(parse('rel.md:3'), const OpenTarget('rel.md', line: 3));
  });

  test('Windows drive letters and names that really contain a colon are not cut', () {
    expect(parse(r'C:\w\b.txt'), const OpenTarget(r'C:\w\b.txt'));
    expect(parse(r'C:\w\b.txt:7:2'), const OpenTarget(r'C:\w\b.txt', line: 7, column: 2));
    expect(parse('/p/odd:12'), const OpenTarget('/p/odd:12'));
    expect(parse('C:12'), const OpenTarget('C:12'));
  });

  test('unknown files keep what was typed; line 0 is line 1 and column 0 is no column', () {
    expect(parse('/p/missing.txt:4'), const OpenTarget('/p/missing.txt:4'));
    expect(parse('/p/a.txt:x'), const OpenTarget('/p/a.txt:x'));
    expect(parse('/p/a.txt:0:0'), const OpenTarget('/p/a.txt', line: 1));
  });
}
