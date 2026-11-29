import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/text/line_ops.dart';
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

  CodeLineSelection sel(int a, int ao, int b, int bo) =>
      CodeLineSelection(baseIndex: a, baseOffset: ao, extentIndex: b, extentOffset: bo);

  test('no selection: sort the whole document; one undo reverts it', () {
    final d = doc('c\na\nb');
    expect(applyLineOpTo(d, LineOp.sortAscending), isTrue);
    expect(d.controller.text, 'a\nb\nc');
    d.controller.undo();
    expect(d.controller.text, 'c\na\nb');
  });

  test('a selection: only its lines; ending at column 0 leaves that line out', () {
    final d = doc('z\nc\na\nb\ny');
    d.controller.selection = sel(1, 1, 4, 0); // c … a … b, 끝은 y 줄 맨 앞
    applyLineOpTo(d, LineOp.sortAscending);
    expect(d.controller.text, 'z\na\nb\nc\ny');
    expect((d.controller.selection.startIndex, d.controller.selection.endIndex), (1, 3), reason: 'result selected');
  });

  test('join the current line with the next; duplicate the current line and select the copy', () {
    final d = doc('one\n  two\nthree');
    expect(applyLineOpTo(d, LineOp.join), isTrue);
    expect(d.controller.text, 'one two\nthree');
    d.controller.selection = const CodeLineSelection.collapsed(index: 1, offset: 2);
    applyLineOpTo(d, LineOp.duplicate);
    expect(d.controller.text, 'one two\nthree\nthree');
    expect(d.controller.selection.startIndex, 2);
    d.controller.selection = const CodeLineSelection.collapsed(index: 2, offset: 0);
    expect(applyLineOpTo(d, LineOp.join), isFalse, reason: 'last line has nothing to join');
  });

  test('nothing to change reports false and adds no undo step', () {
    final d = doc('a\nb');
    expect(applyLineOpTo(d, LineOp.sortAscending), isFalse);
    expect(applyLineOpTo(d, LineOp.removeEmpty), isFalse);
  });

  test('case: the word at the cursor, or the selection; result selected', () {
    final d = doc('let userName = 1;');
    d.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 6);
    expect(changeCaseIn(d, TextCase.snake), isTrue);
    expect(d.controller.text, 'let user_name = 1;');
    expect(d.controller.selectedText, 'user_name');
    d.controller.selection = sel(0, 0, 0, 3);
    changeCaseIn(d, TextCase.upper);
    expect(d.controller.text, 'LET user_name = 1;');
    d.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 15);
    expect(changeCaseIn(d, TextCase.upper), isFalse, reason: 'no word at "= "');
  });

  test('Korean words are found at the cursor but have no case to change', () {
    final d = doc('이름 abc');
    d.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
    expect(changeCaseIn(d, TextCase.upper), isFalse);
  });

  test('a folded document: hidden lines are included and the right lines change', () {
    final d = doc('b\na{\n  z\n  y\n}\nc');
    d.controller.collapseChunk(1, 4); // a{ … } 를 접는다
    expect(applyLineOpTo(d, LineOp.trimTrailing), isFalse);
    expect(applyLineOpTo(d, LineOp.sortAscending), isTrue);
    expect(d.controller.text, '  y\n  z\na{\nb\nc\n}');
  });
}
