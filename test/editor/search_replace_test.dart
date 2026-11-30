import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/search/search_query.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/search_replace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EditorDocument doc(String text) {
    final d = EditorDocument(
      id: 'd1',
      untitledNumber: 1,
      text: text,
      format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    );
    addTearDown(d.dispose);
    return d;
  }

  test('searches the editor text, unsaved edits included', () async {
    final d = doc('one\n');
    d.controller.text = 'one\nneedle two needle\n';
    final hits = await searchOpenDocument(d, const SearchQuery('needle'), relative: 'Untitled 1');
    expect((hits!.documentId, hits.matches, hits.hits.single.line, hits.relative), ('d1', 2, 1, 'Untitled 1'));
    expect(await searchOpenDocument(d, const SearchQuery('absent'), relative: 'x'), isNull);
  });

  test('replaces every match with groups and multi-line matches; one undo reverts all', () {
    final d = doc('a=1\nb=2\nkeep\nc=3');
    final n = replaceInDocument(d, const SearchQuery(r'(\w)=(\d)', regex: true), r'$2:$1');
    expect(n, 3);
    expect(d.controller.text, '1:a\n2:b\nkeep\n3:c');
    expect(replaceInDocument(d, const SearchQuery(r'b\nkeep', regex: true), r'joined'), 1);
    expect(d.controller.text, '1:a\n2:joined\n3:c');
    d.controller.undo();
    expect(d.controller.text, '1:a\n2:b\nkeep\n3:c');
    d.controller.undo();
    expect(d.controller.text, 'a=1\nb=2\nkeep\nc=3');
    expect(replaceInDocument(d, const SearchQuery('zzz'), 'y'), 0);
  });

  test('a folded document is unfolded first so every match is reached', () {
    final d = doc('a{\n  x\n  x\n}\nx');
    d.controller.collapseChunk(0, 3);
    expect(replaceInDocument(d, const SearchQuery('x'), 'y'), 3);
    expect(d.controller.text, 'a{\n  y\n  y\n}\ny');
  });
}
