import 'package:daylight_notebook/core/text/comments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dart = commentStyleFor('dart')!;
  final xml = commentStyleFor('xml')!;

  /// `|` 로 선택의 시작과 끝(또는 커서 하나)을 적은 글에 주석을 전환하고, 같은 표기로 돌려준다.
  String? run(CommentStyle style, String marked, {bool block = false}) {
    final marks = <(int, int)>[];
    final lines = marked.split('\n');
    for (var i = 0; i < lines.length; i++) {
      var at = lines[i].indexOf('|');
      while (at >= 0) {
        marks.add((i, at));
        lines[i] = lines[i].replaceRange(at, at + 1, '');
        at = lines[i].indexOf('|');
      }
    }
    final edit = toggleComment(style, lines, marks.first, marks.last, block: block);
    if (edit == null) return null;
    final result = [...edit.lines];
    final points = {edit.base, edit.extent}.toList()
      ..sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : b.$2 - a.$2);
    for (final (line, column) in points) {
      result[line] = result[line].replaceRange(column, column, '|');
    }
    return result.join('\n');
  }

  group('line comments', () {
    test('the cursor line is commented after its indent and uncommented again', () {
      expect(run(dart, '  var a| = 1;'), '  // var a| = 1;');
      expect(run(dart, '  // var a| = 1;'), '  var a| = 1;');
      expect(run(dart, '  //var a| = 1;'), '  var a| = 1;');
      expect(run(dart, '|'), '// |');
    });

    test('several lines share the shallowest indent; blank lines stay', () {
      expect(run(dart, '|  if (a) {\n\n    b();\n  }|'), '|  // if (a) {\n\n  //   b();\n  // }|');
      expect(run(dart, '|  // if (a) {\n\n  //   b();\n  // }|'), '|  if (a) {\n\n    b();\n  }|');
    });

    test('a partly commented selection is commented as a whole', () {
      expect(run(dart, '|// a\nb|'), '|// // a\n// b|');
    });

    test('a selection ending at the start of a line leaves that line alone', () {
      expect(run(dart, '|a\nb\n|c'), '|// a\n// b\n|c');
    });

    test('each language has its own mark', () {
      expect(run(commentStyleFor('python')!, 'x| = 1'), '# x| = 1');
      expect(run(commentStyleFor('sql')!, 'select| 1'), '-- select| 1');
      expect(run(commentStyleFor('ini', fileName: 'a.ini')!, 'k| = 1'), '; k| = 1');
      expect(run(commentStyleFor('ini', fileName: 'a.ini')!, '# k| = 1'), 'k| = 1');
      expect(run(commentStyleFor('ini', fileName: 'Cargo.toml')!, 'k| = 1'), '# k| = 1');
    });

    test('Batch knows rem in any case and ::, but not a word starting with rem', () {
      final dos = commentStyleFor('dos')!;
      expect(run(dos, 'echo| hi'), 'REM echo| hi');
      expect(run(dos, 'rem echo| hi'), 'echo| hi');
      expect(run(dos, ':: echo| hi'), 'echo| hi');
      expect(run(dos, 'remove| x'), 'REM remove| x');
    });

    test('a language without line comments wraps the lines in one block comment', () {
      expect(run(xml, '  <a>|</a>'), '  <!-- <a>|</a> -->');
      expect(run(xml, '  <!-- <a>|</a> -->'), '  <a>|</a>');
      final css = commentStyleFor('css')!;
      expect(run(css, '|a {\n}|'), '/* |a {\n}| */');
      expect(run(css, '/* |a {\n}| */'), '|a {\n}|');
    });
  });

  group('block comments', () {
    test('the selection is wrapped, and the same keys unwrap it', () {
      expect(run(dart, 'f(|a, b|);', block: true), 'f(/* |a, b| */);');
      expect(run(dart, 'f(/* |a, b| */);', block: true), 'f(|a, b|);');
      expect(run(dart, 'f(|/* a, b */|);', block: true), 'f(|a, b|);');
    });

    test('across lines', () {
      expect(run(dart, 'x |a\nb| y', block: true), 'x /* |a\nb| */ y');
      expect(run(dart, 'x /* |a\nb| */ y', block: true), 'x |a\nb| y');
    });

    test('without a selection the whole line is wrapped', () {
      expect(run(dart, '  a|;', block: true), '  /* a|; */');
    });

    test('languages without block comments, or without comments at all, do nothing', () {
      expect(run(commentStyleFor('python')!, '|a|', block: true), isNull);
      expect(commentStyleFor('json', fileName: 'a.json'), isNull);
      expect(commentStyleFor('json', fileName: 'a.jsonc'), isNotNull);
      expect(commentStyleFor('plain'), isNull);
      expect(commentStyleFor('diff'), isNull);
    });
  });
}
