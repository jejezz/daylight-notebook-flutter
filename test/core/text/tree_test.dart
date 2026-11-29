import 'package:daylight_notebook/core/text/formatters.dart';
import 'package:daylight_notebook/core/text/tree.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('JSON', () {
    test('values are kept as written; strings are unescaped; order is kept', () {
      final root = parseJsonTree('{"b": 1.50, "a": [true, null, "x\\ny"], "big": 12345678901234567890}').root!;
      expect(root.kind, TreeKind.object);
      expect([for (final c in root.children) c.name], ['b', 'a', 'big']);
      expect(root.children[0].value, '1.50');
      expect(root.children[2].value, '12345678901234567890');
      final a = root.children[1];
      expect([for (final c in a.children) c.kind], [TreeKind.boolean, TreeKind.nul, TreeKind.string]);
      expect(a.children[2].value, 'x\ny');
      expect(a.children[2].index, 2);
    });

    test('paths: dots for plain keys, brackets for others and for items', () {
      final root = parseJsonTree('{"users": [{"first name": "A", "id": 1}]}').root!;
      final user = root.children.single.children.single;
      expect(jsonPathOf(root), r'$');
      expect(jsonPathOf(user), r'$.users[0]');
      expect(jsonPathOf(user.children[0]), r'$.users[0]["first name"]');
      expect(jsonPathOf(user.children[1]), r'$.users[0].id');
    });

    test('offsets point at each value; errors give the place and kind', () {
      const text = '{\n  "a": [1, 2]\n}';
      final root = parseJsonTree(text).root!;
      expect(text.substring(root.children.single.offset).startsWith('[1, 2]'), isTrue);
      final e = parseJsonTree('{"a": [1, 2,]}').error!;
      expect((e.kind, e.offset, e.found), (FormatErrorKind.unexpected, 12, ']'));
      expect(parseJsonTree('{"a": ').error!.kind, FormatErrorKind.unexpectedEnd);
    });
  });

  group('XML', () {
    const xml =
        '<?xml version="1.0"?>\n<catalog>\n  <!-- books -->\n  <book id="b1" lang=\'ko\'>Tom &amp; Jerry</book>\n'
        '  <book id="b2"><title>Two</title></book>\n  <note/>\n</catalog>\n';

    test('elements, attributes first, text, comments; entities are unescaped', () {
      final doc = parseXmlTree(xml).root!;
      expect([for (final c in doc.children) c.name], ['#pi', 'catalog']);
      final catalog = doc.children[1];
      expect([for (final c in catalog.children) c.name], ['#comment', 'book', 'book', 'note']);
      final b1 = catalog.children[1];
      expect(
        [for (final c in b1.children) (c.kind, c.name, c.value)],
        [(TreeKind.attribute, 'id', 'b1'), (TreeKind.attribute, 'lang', 'ko'), (TreeKind.text, '#text', 'Tom & Jerry')],
      );
      expect(catalog.children[0].value, 'books');
    });

    test('paths number repeated siblings only', () {
      final catalog = parseXmlTree(xml).root!.children[1];
      final b2 = catalog.children[2];
      expect(xmlPathOf(catalog), '/catalog');
      expect(xmlPathOf(b2), '/catalog/book[2]');
      expect(xmlPathOf(b2.children[0]), '/catalog/book[2]/@id');
      expect(xmlPathOf(b2.children[1]), '/catalog/book[2]/title');
      expect(xmlPathOf(catalog.children[3]), '/catalog/note');
    });

    test('a wrong closing tag is reported where it is', () {
      final e = parseXmlTree('<a><b></a>').error!;
      expect((e.kind, e.offset, e.found, e.expected), (FormatErrorKind.mismatchedTag, 6, 'a', 'b'));
    });
  });
}
