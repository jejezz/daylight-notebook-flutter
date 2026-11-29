import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/edit_ops.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  EditorDocument doc(String text) {
    final d = EditorDocument(
      id: 'd',
      untitledNumber: 1,
      text: text,
      format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    );
    addTearDown(d.dispose);
    return d;
  }

  void at(EditorDocument d, int line, int column) =>
      d.controller.selection = CodeLineSelection.collapsed(index: line, offset: column);

  /// 북마크한 줄의 글.
  List<String> marked(EditorDocument d) => [for (final l in d.bookmarks) d.controller.codeLines[l].text];

  test('toggle, next and previous wrap around', () {
    final d = doc('a\nb\nc\nd');
    d
      ..toggleBookmark(1)
      ..toggleBookmark(3);
    expect(d.bookmarks, [1, 3]);
    expect((d.nextBookmark(1), d.nextBookmark(3), d.nextBookmark(0)), (3, 1, 1));
    expect((d.nextBookmark(3, backwards: true), d.nextBookmark(1, backwards: true)), (1, 3));
    d.toggleBookmark(1);
    expect(d.bookmarks, [3]);
    d.clearBookmarks();
    expect(d.nextBookmark(0), isNull);
  });

  test('typing on the line keeps it; Enter above moves it down; deleting a line above moves it up', () {
    final d = doc('one\ntwo\nthree\nfour');
    d.toggleBookmark(2); // three
    at(d, 2, 5);
    d.controller.replaceSelection('!');
    expect(marked(d), ['three!']);
    at(d, 0, 3);
    d.controller.applyNewLine();
    expect(marked(d), ['three!']);
    expect(d.bookmarks, [3]);
    // 빈 줄(1)을 지운다.
    at(d, 1, 0);
    d.controller.deleteBackward();
    expect(marked(d), ['three!']);
    expect(d.bookmarks, [2]);
  });

  test('Enter at the start of the bookmarked line moves the bookmark with its text', () {
    final d = doc('a\nmark\nc');
    d.toggleBookmark(1);
    at(d, 1, 0);
    d.controller.applyNewLine();
    expect(marked(d), ['mark']);
  });

  test('pasting several lines above shifts the bookmark by that many', () {
    final d = doc('x\ny\nz');
    d.toggleBookmark(2);
    at(d, 0, 0);
    d.controller.replaceSelection('p1\np2\np3\n');
    expect(marked(d), ['z']);
  });

  test('a deleted bookmarked range is gone; a bookmark after it moves up', () {
    final d = doc('a\nb\nc\nd\ne');
    d
      ..toggleBookmark(2)
      ..toggleBookmark(4);
    d.controller.selection = const CodeLineSelection(baseIndex: 1, baseOffset: 1, extentIndex: 3, extentOffset: 1);
    d.controller.replaceSelection('');
    expect(d.controller.text, 'a\nb\ne');
    expect(marked(d), ['e']);
  });

  test('undo brings lines back; the bookmark follows', () {
    final d = doc('a\nb\nc');
    d.toggleBookmark(2);
    at(d, 0, 1);
    d.controller.applyNewLine();
    expect(d.bookmarks, [3]);
    d.controller.undo();
    expect(marked(d), ['c']);
  });

  test('restoring keeps only lines that exist', () {
    final d = doc('a\nb');
    d.restoreBookmarks([1, 5, -1]);
    expect(d.bookmarks, [1]);
  });

  test('jump, copy and delete bookmarked lines (one undo)', () {
    final d = doc('a\nb\nc\nd');
    d
      ..toggleBookmark(1)
      ..toggleBookmark(3);
    at(d, 0, 0);
    expect(goToBookmark(d), isTrue);
    expect(d.controller.selection.extentIndex, 1);
    expect(goToBookmark(d), isTrue);
    expect(d.controller.selection.extentIndex, 3);
    expect(goToBookmark(d, backwards: true), isTrue);
    expect(d.controller.selection.extentIndex, 1);
    expect(bookmarkedText(d), 'b\nd');
    expect(deleteBookmarkedLines(d), 2);
    expect(d.controller.text, 'a\nc');
    expect(d.bookmarks, isEmpty);
    d.controller.undo();
    expect(d.controller.text, 'a\nb\nc\nd');
  });
}
