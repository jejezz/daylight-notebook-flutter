import 'package:daylight_notebook/core/text/diff.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> kinds(DiffResult d) => [for (final r in d.rows) '${r.kind.name[0]}${r.left ?? '-'}:${r.right ?? '-'}'];

  test('same files have no blocks', () {
    final d = diffLines(['a', 'b'], ['a', 'b']);
    expect(d.blocks, isEmpty);
    expect(kinds(d), ['s0:0', 's1:1']);
  });

  test('removed, added and changed lines line up side by side', () {
    final d = diffLines(['a', 'b', 'c', 'd'], ['a', 'x', 'c', 'd', 'e']);
    expect(kinds(d), ['s0:0', 'c1:1', 's2:2', 's3:3', 'a-:4']);
    expect([for (final b in d.blocks) (b.start, b.end)], [(1, 2), (4, 5)]);
    expect((d.added, d.removed), (2, 1));
    final e = diffLines(['a', 'gone', 'b'], ['a', 'b']);
    expect(kinds(e), ['s0:0', 'r1:-', 's2:1']);
  });

  test('the shortest edit: a moved line is one removal and one addition, not a rewrite', () {
    final d = diffLines(['1', '2', '3', '4', '5'], ['2', '3', '4', '5', '1']);
    expect(d.removed, 1);
    expect(d.added, 1);
  });

  test('ignoring whitespace treats re-indented lines as the same', () {
    expect(diffLines(['  a  b'], ['a b']).blocks, hasLength(1));
    expect(diffLines(['  a  b'], ['a b'], ignoreWhitespace: true).blocks, isEmpty);
  });

  test('too many differences give up on the shortest answer but stay correct', () {
    final a = [for (var i = 0; i < 300; i++) 'a$i'];
    final b = [for (var i = 0; i < 300; i++) 'b$i'];
    final d = diffLines(a, b, maxEdits: 10);
    expect(d.truncated, isTrue);
    expect(d.rows.where((r) => r.left != null), hasLength(300));
    expect(d.rows.where((r) => r.right != null), hasLength(300));
  });

  test('empty sides and the changed part of a line', () {
    expect(kinds(diffLines([], ['x'])), ['a-:0']);
    expect(kinds(diffLines(['x'], [])), ['r0:-']);
    expect(changedSpan('let value = 1;', 'let value = 22;'), (start: 12, leftEnd: 13, rightEnd: 14));
  });
}
