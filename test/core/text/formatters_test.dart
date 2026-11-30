import 'package:daylight_notebook/core/text/formatters.dart';
import 'package:daylight_notebook/core/text/indent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('JSON', () {
    test('indents objects and arrays; empty ones stay short; final newline follows the input', () {
      expect(
        formatJson('{"a":1,"b":[true,null,{}],"c":[]}').text,
        '{\n  "a": 1,\n  "b": [\n    true,\n    null,\n    {}\n  ],\n  "c": []\n}',
      );
      expect(formatJson('[1,2]\n').text, '[\n  1,\n  2\n]\n');
      expect(formatJson('{"a":1}', indent: '\t').text, '{\n\t"a": 1\n}');
    });

    test('values are kept exactly as written', () {
      const src = '{"n":1.50,"e":1e5,"big":12345678901234567890,"s":"\\u00e9\\n\\"q\\"","k":"한글"}';
      final out = formatJson(src).text!;
      for (final token in ['1.50', '1e5', '12345678901234567890', r'"\u00e9\n\"q\""', '"한글"']) {
        expect(out, contains(token));
      }
    });

    test('compact makes one line without spaces', () {
      expect(formatJson('{\n  "a": [ 1, 2 ],\n  "b": "x y"\n}\n', compact: true).text, '{"a":[1,2],"b":"x y"}');
    });

    test('errors say where', () {
      final missing = formatJson('{"a": 1,}');
      expect((missing.error!.kind, missing.error!.offset, missing.error!.found), (FormatErrorKind.unexpected, 8, '}'));
      expect(formatJson('[1, 2').error!.kind, FormatErrorKind.unexpectedEnd);
      expect(formatJson('{"a": tru}').error!.offset, 6);
      expect(formatJson('[1] 2').error!.offset, 4);
      expect(formatJson('"open').error!.kind, FormatErrorKind.unexpectedEnd);
    });
  });

  group('XML', () {
    test('nested elements indent; text-only elements stay on one line; markup is kept as written', () {
      const src = '<?xml version="1.0"?><root a="x > y"><item id=\'1\'>one</item><empty/><!-- note --><x></x></root>';
      expect(
        formatXml(src).text,
        [
          '<?xml version="1.0"?>',
          '<root a="x > y">',
          "  <item id='1'>one</item>",
          '  <empty/>',
          '  <!-- note -->',
          '  <x></x>',
          '</root>',
        ].join('\n'),
      );
    });

    test('re-indents already formatted XML the same way, keeps CDATA, follows the final newline', () {
      const src = '<a>\n      <b>\n  <c>t</c>\n</b>\n<![CDATA[ <raw> ]]>\n</a>\n';
      expect(formatXml(src).text, '<a>\n  <b>\n    <c>t</c>\n  </b>\n  <![CDATA[ <raw> ]]>\n</a>\n');
    });

    test('mixed text and elements: each on its own line', () {
      expect(formatXml('<p>Hello <b>you</b> there</p>').text, '<p>\n  Hello\n  <b>you</b>\n  there\n</p>');
    });

    test('mismatched or unclosed tags fail with the position', () {
      final bad = formatXml('<a><b></a>');
      expect(
        (bad.error!.kind, bad.error!.found, bad.error!.expected, bad.error!.offset),
        (FormatErrorKind.mismatchedTag, 'a', 'b', 6),
      );
      expect(formatXml('<a><br></a>').error!.kind, FormatErrorKind.mismatchedTag, reason: 'HTML void tags are not XML');
      expect(formatXml('<a>').error!.kind, FormatErrorKind.unexpectedEnd);
      expect(formatXml('</a>').error!.kind, FormatErrorKind.unexpected);
    });
  });

  group('indent detection', () {
    test('tabs, 2 or 4 spaces, or the fallback', () {
      expect(detectIndent('{\n\t"a": 1\n}'), '\t');
      expect(detectIndent('a:\n  b:\n    c: 1\n  d: 2'), '  ');
      expect(detectIndent('def f():\n    if x:\n        y()\n    return'), '    ');
      expect(detectIndent('flat\ntext'), '  ');
      expect(detectIndent('flat', fallback: '    '), '    ');
    });
  });

  group('indent style', () {
    test('detects tabs and space widths; nothing indented gives null', () {
      expect(detectIndentStyle('{\n\t"a": 1\n}'), const IndentStyle.tabs());
      expect(detectIndentStyle('def f():\n    if x:\n        y()\n    return'), const IndentStyle.spaces(4));
      expect(detectIndentStyle('flat\ntext'), isNull);
      expect(detectIndentStyle(''), isNull);
    });

    test('settings names round-trip; bad ones are ignored', () {
      for (final s in [const IndentStyle.tabs(), const IndentStyle.spaces(2), const IndentStyle.spaces(4)]) {
        expect(IndentStyle.decode(s.encode()), s);
      }
      expect(IndentStyle.decode('space0'), isNull);
      expect(IndentStyle.decode(null), isNull);
    });

    test('reindent converts leading whitespace by visual width, leaves inner tabs alone', () {
      final (spaces, n) = reindent('\tif x:\n\t\ty\t# note\nz', const IndentStyle.spaces(4), tabSize: 4);
      expect((spaces, n), ('    if x:\n        y\t# note\nz', 2));
      final (tabs, _) = reindent('    a\n      b\n  \tc', const IndentStyle.tabs(), tabSize: 4);
      expect(tabs, '\ta\n\t  b\n\tc');
      expect(reindent('no indent', const IndentStyle.tabs(), tabSize: 4).$2, 0);
    });
  });
}
