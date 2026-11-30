import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/text/indent.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  void tabAtStart(EditorDocument d, int line) {
    d.controller.selection = CodeLineSelection.collapsed(index: line, offset: 0);
    d.controller.applyIndent();
  }

  test('a tab-indented file is detected and Tab inserts a tab', () {
    final d = doc('if x {\n\ty()\n}');
    expect(d.indent, const IndentStyle.tabs());
    tabAtStart(d, 2);
    expect(d.controller.text, 'if x {\n\ty()\n\t}');
  });

  test('a file without indented lines uses the default; changing the style changes Tab', () {
    final before = EditorDocument.defaultIndent;
    addTearDown(() => EditorDocument.defaultIndent = before);
    EditorDocument.defaultIndent = const IndentStyle.spaces(2);
    final d = doc('flat');
    expect(d.indent, const IndentStyle.spaces(2));
    tabAtStart(d, 0);
    expect(d.controller.text, '  flat');
    d.setIndent(const IndentStyle.spaces(4));
    d.controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    d.controller.applyIndent();
    expect(d.controller.text, '      flat', reason: 'aligned to the next 4-column stop');
  });

  test('converting rewrites only leading indentation, as one undo step, and switches the style', () {
    final d = doc('def f():\n    x = "a    b"\n        y()');
    expect(d.indent, const IndentStyle.spaces(4));
    expect(d.convertIndentation(const IndentStyle.tabs(4)), 2);
    expect(d.controller.text, 'def f():\n\tx = "a    b"\n\t\ty()');
    expect(d.indent.useTabs, isTrue);
    d.controller.undo();
    expect(d.controller.text, 'def f():\n    x = "a    b"\n        y()');
  });

  test('the default indentation setting is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await EditorSettings.load();
    expect(a.defaultIndent, const IndentStyle.spaces(4));
    a.setDefaultIndent(const IndentStyle.tabs());
    final b = await EditorSettings.load();
    expect(b.defaultIndent, const IndentStyle.tabs());
  });
}
