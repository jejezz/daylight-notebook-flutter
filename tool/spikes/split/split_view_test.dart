// Can one document be shown in two editors (F-11)? docs/spikes/split-view.md
//
//   flutter test tool/spikes/split/split_view_test.dart
//
// The tests state what the fork does today, including the parts that are wrong
// for a split view.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

const _longLine = 'abcdefghij abcdefghij abcdefghij abcdefghij abcdefghij abcdefghij';
const _text = '$_longLine\n$_longLine\n$_longLine';

class _Pane {
  _Pane(this.width, CodeLineEditingController controller, {Key? key})
      : scroll = CodeScrollController(),
        focus = FocusNode() {
    widget = SizedBox(
      key: key,
      width: width,
      height: 280,
      child: CodeEditor(
        controller: controller,
        scrollController: scroll,
        focusNode: focus,
        wordWrap: true,
        style: const CodeEditorStyle(fontSize: 14),
      ),
    );
  }

  final double width;
  final CodeScrollController scroll;
  final FocusNode focus;
  late final Widget widget;
}

Future<void> _pump(WidgetTester tester, List<_Pane> panes) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final p in panes) p.widget]),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 200));
}

/// Offset reached by pressing "down" once from the start of the first line.
Future<CodeLinePosition> _down(WidgetTester tester, CodeLineEditingController c) async {
  c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
  await tester.pump();
  c.moveCursor(AxisDirection.down);
  await tester.pump(const Duration(milliseconds: 100));
  return CodeLinePosition(index: c.selection.extentIndex, offset: c.selection.extentOffset);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('two editors on one controller build, and edits reach both', (tester) async {
    final c = CodeLineEditingController.fromText(_text);
    final a = _Pane(300, c), b = _Pane(480, c);
    await _pump(tester, [a, b]);
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    c.replaceSelection('XYZ ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(c.codeLines[0].text, startsWith('XYZ abc'));
    await _finish(tester);
  });

  testWidgets('cursor and selection are shared (not independent per pane)', (tester) async {
    final c = CodeLineEditingController.fromText(_text);
    final a = _Pane(300, c), b = _Pane(480, c);
    await _pump(tester, [a, b]);
    await tester.tapAt(tester.getTopLeft(find.byType(CodeEditor).first) + const Offset(60, 8));
    await tester.pump(const Duration(milliseconds: 500));
    final afterA = c.selection;
    await tester.tapAt(tester.getTopLeft(find.byType(CodeEditor).last) + const Offset(200, 8));
    await tester.pump(const Duration(milliseconds: 500));
    expect(c.selection, isNot(afterA));
    await _finish(tester);
  });

  testWidgets('up/down in the left pane uses the layout of the pane bound last', (tester) async {
    final c = CodeLineEditingController.fromText(_text);
    // Alone, each width wraps the line at a different offset.
    final narrowAlone = _Pane(300, c);
    await _pump(tester, [narrowAlone]);
    final narrow = await _down(tester, c);
    await _finish(tester);

    final c2 = CodeLineEditingController.fromText(_text);
    final a = _Pane(300, c2), b = _Pane(480, c2);
    await _pump(tester, [a, b]);
    a.focus.requestFocus();
    await tester.pump();
    final inLeft = await _down(tester, c2);
    // ignore: avoid_print
    print('narrow alone → $narrow ; left pane with a wider pane beside it → $inLeft');
    expect(inLeft, isNot(narrow));
    await _finish(tester);
  });

  testWidgets('closing the pane bound last leaves the other without a layout', (tester) async {
    final c = CodeLineEditingController.fromText(_text);
    final a = _Pane(300, c, key: const ValueKey('a')), b = _Pane(480, c, key: const ValueKey('b'));
    await _pump(tester, [a]);
    final alone = await _down(tester, c);
    await _pump(tester, [a, b]);
    await _pump(tester, [a]);
    final afterClose = await _down(tester, c);
    // ignore: avoid_print
    print('before split → $alone ; after closing the second pane → $afterClose');
    expect(afterClose, isNot(alone));
    await _finish(tester);
  });

  testWidgets('each pane scrolls on its own', (tester) async {
    final c = CodeLineEditingController.fromText(List.generate(200, (i) => 'line $i').join('\n'));
    final a = _Pane(300, c), b = _Pane(480, c);
    await _pump(tester, [a, b]);
    a.scroll.verticalScroller.jumpTo(600);
    await tester.pump(const Duration(milliseconds: 100));
    expect(a.scroll.verticalScroller.offset, 600);
    expect(b.scroll.verticalScroller.offset, 0);
    await _finish(tester);
  });

  testWidgets('two controllers kept in step share text but keep their own cursor', (tester) async {
    final left = CodeLineEditingController.fromText(_text);
    final right = CodeLineEditingController(codeLines: left.codeLines);
    var syncing = false;
    void mirror(CodeLineEditingController from, CodeLineEditingController to) {
      if (syncing || to.codeLines.equals(from.codeLines)) return;
      syncing = true;
      final index = to.selection.extentIndex.clamp(0, from.codeLines.length - 1);
      final offset = to.selection.extentOffset.clamp(0, from.codeLines[index].length);
      to.value = CodeLineEditingValue(
        codeLines: from.codeLines,
        selection: CodeLineSelection.collapsed(index: index, offset: offset),
      );
      syncing = false;
    }

    left.addListener(() => mirror(left, right));
    right.addListener(() => mirror(right, left));
    final a = _Pane(300, left), b = _Pane(480, right);
    await _pump(tester, [a, b]);
    right.selection = const CodeLineSelection.collapsed(index: 2, offset: 5);
    left.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    left.replaceSelection('XYZ ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(right.codeLines[0].text, startsWith('XYZ abc'));
    expect(right.selection.extentIndex, 2);
    expect(right.selection.extentOffset, 5);
    // Undo history is per controller, which a real implementation must unify.
    // ignore: avoid_print
    print('left canUndo ${left.canUndo}, right canUndo ${right.canUndo}');
    await _finish(tester);
  });
}
