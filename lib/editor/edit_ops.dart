// 줄 작업·대소문자 바꾸기를 편집기에 적용한다 (E-06, E-07). 글 바꾸기는 lib/core/text/line_ops.dart.
//
// - 줄 작업의 대상: 선택이 걸친 줄들. 선택이 다음 줄 맨 앞에서 끝나면 그 줄은 빼고 (다른 편집기와 같다).
//   선택이 없으면 정렬·중복·빈 줄·뒤 공백은 문서 전체, 합치기는 지금 줄과 다음 줄, 복제는 지금 줄.
// - 대소문자의 대상: 선택한 글, 없으면 커서가 있는 낱말 (한글 포함).
// - 편집 한 번 = 실행 취소 한 번. 결과를 선택해 둔다. 접힌 곳은 먼저 편다.

import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

import '../core/document/text_codec.dart';
import '../core/text/brackets.dart';
import '../core/text/code_mask.dart';
import '../core/text/comments.dart';
import '../core/text/convert.dart';
import '../core/text/formatters.dart';
import '../core/text/line_ops.dart';
import 'editor_document.dart';
import 'folding.dart';

/// [doc] 에서 [op] 를 한다. 바뀐 것이 없으면 false.
bool applyLineOpTo(EditorDocument doc, LineOp op) {
  final c = doc.controller;
  final s = _selectionUnfolded(c);
  final lines = c.codeLines;
  int first, last;
  if (s.isCollapsed) {
    switch (op) {
      case LineOp.join:
        if (s.extentIndex >= lines.length - 1) return false;
        (first, last) = (s.extentIndex, s.extentIndex + 1);
      case LineOp.duplicate:
        (first, last) = (s.extentIndex, s.extentIndex);
      default:
        (first, last) = (0, lines.length - 1);
    }
  } else {
    first = s.startIndex;
    last = s.endIndex;
    if (last > first && s.endOffset == 0) last--;
  }
  final before = [for (var i = first; i <= last; i++) lines[i].text];
  final after = applyLineOp(op, before);
  if (_same(before, after)) return false;
  final range = CodeLineSelection(baseIndex: first, baseOffset: 0, extentIndex: last, extentOffset: lines[last].length);
  c.runRevocableOp(() => c.replaceSelection(after.join('\n'), range));
  // 결과 줄을 선택해 둔다 (복제는 새로 생긴 아래 묶음).
  final startLine = op == LineOp.duplicate ? first + before.length : first;
  final endLine = first + after.length - 1;
  final newLines = c.codeLines;
  c.selection = after.isEmpty
      ? CodeLineSelection.collapsed(index: first.clamp(0, newLines.length - 1), offset: 0)
      : CodeLineSelection(
          baseIndex: startLine,
          baseOffset: 0,
          extentIndex: endLine,
          extentOffset: newLines[endLine].length,
        );
  return true;
}

/// [doc] 의 선택(없으면 커서 낱말)을 [kind] 로 바꾼다. 바뀐 것이 없으면 false.
bool changeCaseIn(EditorDocument doc, TextCase kind) {
  final c = doc.controller;
  var s = _selectionUnfolded(c);
  if (s.isCollapsed) {
    final word = _wordAt(c.codeLines[s.extentIndex].text, s.extentOffset);
    if (word == null) return false;
    s = CodeLineSelection(
      baseIndex: s.extentIndex,
      baseOffset: word.$1,
      extentIndex: s.extentIndex,
      extentOffset: word.$2,
    );
  }
  final text = _textOf(c, s);
  final changed = changeCase(kind, text);
  if (changed == text) return false;
  c.runRevocableOp(() => c.replaceSelection(changed, s));
  // 바꾼 글을 선택해 둔다.
  final start = s.start;
  final parts = changed.split('\n');
  final endIndex = start.index + parts.length - 1;
  final endOffset = parts.length == 1 ? start.offset + parts.single.length : parts.last.length;
  c.selection = CodeLineSelection(
    baseIndex: start.index,
    baseOffset: start.offset,
    extentIndex: endIndex,
    extentOffset: endOffset,
  );
  return true;
}

/// [doc] 에서 고른 글. 없으면 빈 글.
String selectedTextOf(EditorDocument doc) {
  final c = doc.controller;
  final s = c.selection;
  return s.isCollapsed ? '' : _textOf(c, _selectionUnfolded(c));
}

/// [doc] 의 선택을 [conversion] 으로 바꾸고 결과를 선택한다 (E-10). 고른 글이 없으면 false.
/// 바꿀 수 없는 글이면 [ConversionException] (글은 그대로).
bool convertSelectionIn(EditorDocument doc, TextConversion conversion) {
  if (doc.readOnly != null || doc.controller.selection.isCollapsed) return false;
  final c = doc.controller;
  final s = _selectionUnfolded(c);
  final changed = convertText(conversion, _textOf(c, s)).replaceAll('\r\n', '\n');
  c.runRevocableOp(() => c.replaceSelection(changed, s));
  final start = s.start;
  final parts = changed.split('\n');
  c.selection = CodeLineSelection(
    baseIndex: start.index,
    baseOffset: start.offset,
    extentIndex: start.index + parts.length - 1,
    extentOffset: parts.length == 1 ? start.offset + parts.single.length : parts.last.length,
  );
  return true;
}

/// [doc] 의 선택에 주석을 전환한다 (E-03). [block] 이면 블록 주석. 주석이 없는 언어면 false.
bool toggleCommentIn(EditorDocument doc, {bool block = false}) {
  if (doc.readOnly != null) return false;
  final style = commentStyleFor(doc.language.id, fileName: doc.fileName);
  if (style == null || (block && style.block == null)) return false;
  final c = doc.controller;
  final s = _selectionUnfolded(c);
  final lines = c.codeLines;
  // 선택이 걸친 줄만 넘긴다 (큰 문서 전체를 만들지 않는다).
  final first = s.startIndex, last = s.endIndex;
  final before = [for (var i = first; i <= last; i++) lines[i].text];
  final edit = toggleComment(
    style,
    before,
    (s.baseIndex - first, s.baseOffset),
    (s.extentIndex - first, s.extentOffset),
    block: block,
  );
  if (edit == null || _same(before, edit.lines)) return false;
  final range = CodeLineSelection(baseIndex: first, baseOffset: 0, extentIndex: last, extentOffset: lines[last].length);
  c.runRevocableOp(() => c.replaceSelection(edit.lines.join('\n'), range));
  c.selection = CodeLineSelection(
    baseIndex: first + edit.base.$1,
    baseOffset: edit.base.$2,
    extentIndex: first + edit.extent.$1,
    extentOffset: edit.extent.$2,
  );
  return true;
}

/// 다음(또는 앞) 북마크로 커서를 옮긴다 (S-06). 접혀 있으면 편다. 북마크가 없으면 false.
bool goToBookmark(EditorDocument doc, {bool backwards = false}) {
  final c = doc.controller;
  final here = realLineOf(c.codeLines, c.selection.extentIndex);
  final target = doc.nextBookmark(here, backwards: backwards);
  if (target == null) return false;
  final line = revealLine(c, doc.chunks, target).clamp(0, c.codeLines.length - 1);
  c.selection = CodeLineSelection.collapsed(index: line, offset: 0);
  c.makeCursorCenterIfInvisible();
  return true;
}

/// 커서 옆 괄호의 짝으로 커서를 옮긴다 (S-07): 짝 괄호 바로 앞. 다시 하면 돌아온다. 괄호가 없으면 false.
bool goToMatchingBracket(EditorDocument doc) {
  final c = doc.controller;
  final s = c.selection;
  final lines = c.codeLines;
  final pair = matchBracket(
    lines.length,
    (i) => lines[i].text,
    s.extentIndex,
    s.extentOffset,
    preferAfter: true,
    marks: syntaxMarksFor(doc.language.id),
  );
  if (pair == null) return false;
  // 커서가 가리키는 괄호 (뒤 글자가 괄호면 그것, 아니면 앞 글자)의 반대쪽으로.
  final text = lines[s.extentIndex].text;
  final after = s.extentOffset < text.length && '()[]{}'.contains(text[s.extentOffset]);
  final here = after ? s.extentOffset : s.extentOffset - 1;
  final onOpen = pair.openLine == s.extentIndex && pair.openColumn == here;
  final (line, column) = onOpen ? (pair.closeLine, pair.closeColumn) : (pair.openLine, pair.openColumn);
  c.selection = CodeLineSelection.collapsed(index: line, offset: column);
  c.makeCursorCenterIfInvisible();
  return true;
}

/// 키보드 블록 선택 (S-03): 블록의 움직이는 모서리를 [direction] 으로 한 칸. 블록이 없으면 커서(또는 선택)에서 시작한다.
/// 끌어서 만드는 블록(Alt+끌기)과 같은 블록이라 입력·붙여넣기·지우기가 줄마다 된다. 열은 짧은 줄보다 길어질 수 있다
/// (블록 안 가장 긴 줄까지).
void extendBlock(EditorDocument doc, AxisDirection direction) {
  final c = doc.controller;
  final lines = c.codeLines;
  final s = c.selection;
  final block =
      c.blockSelection.value ??
      CodeBlockSelection(
        baseIndex: s.baseIndex,
        baseColumn: s.baseOffset,
        extentIndex: s.extentIndex,
        extentColumn: s.extentOffset,
      );
  var line = block.extentIndex, column = block.extentColumn;
  switch (direction) {
    case AxisDirection.up:
      line = (line - 1).clamp(0, lines.length - 1);
    case AxisDirection.down:
      line = (line + 1).clamp(0, lines.length - 1);
    case AxisDirection.left:
      column = column > 0 ? column - 1 : 0;
    case AxisDirection.right:
      var longest = 0;
      for (
        var i = block.startIndex < line ? block.startIndex : line;
        i <= (block.endIndex > line ? block.endIndex : line);
        i++
      ) {
        if (lines[i].length > longest) longest = lines[i].length;
      }
      if (column < longest) column++;
  }
  final next = CodeBlockSelection(
    baseIndex: block.baseIndex,
    baseColumn: block.baseColumn,
    extentIndex: line,
    extentColumn: column,
  );
  // 커서를 옮기면 블록이 지워지므로 블록은 그 뒤에 (포크의 Alt+끌기와 같은 순서).
  c.value = c.value.copyWith(
    selection: CodeLineSelection.collapsed(
      index: line,
      offset: column < lines[line].length ? column : lines[line].length,
    ),
    composing: TextRange.empty,
  );
  c.blockSelection.value = next;
  c.makeCursorVisible();
}

/// 북마크한 줄의 글 (줄바꿈으로 잇는다).
String bookmarkedText(EditorDocument doc) {
  final lines = doc.controller.text.split('\n');
  return [
    for (final b in doc.bookmarks)
      if (b < lines.length) lines[b],
  ].join('\n');
}

/// 북마크한 줄을 지운다 (실행 취소 한 번). 지운 줄 수.
int deleteBookmarkedLines(EditorDocument doc) {
  final c = doc.controller;
  final marks = doc.bookmarks.toSet();
  if (marks.isEmpty) return 0;
  _selectionUnfolded(c);
  final lines = c.text.split('\n');
  final kept = [
    for (final (i, l) in lines.indexed)
      if (!marks.contains(i)) l,
  ];
  final all = c.codeLines;
  c.runRevocableOp(
    () => c.replaceSelection(
      kept.join('\n'),
      CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: all.length - 1, extentOffset: all.last.length),
    ),
  );
  doc.clearBookmarks();
  c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
  return lines.length - kept.length;
}

/// 정렬(E-09)에 실패한 곳: 문서 안 실제 줄·열 (0부터)과 이유.
typedef FormatFailure = ({int line, int column, FormatError error});

/// JSON·XML 문서를 정렬한다 (선택이 있으면 선택만). [compact] 면 JSON 을 한 줄로. 들여쓰기는 문서의 것(탭이나 공백 몇 칸).
/// 성공하면 null, 실패하면 그 자리 — 글은 그대로다.
FormatFailure? formatIn(EditorDocument doc, {bool compact = false}) {
  final c = doc.controller;
  final s = _selectionUnfolded(c);
  final whole = s.isCollapsed;
  final lines = c.codeLines;
  final range = whole
      ? CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: lines.length - 1, extentOffset: lines.last.length)
      : CodeLineSelection(
          baseIndex: s.start.index,
          baseOffset: s.start.offset,
          extentIndex: s.end.index,
          extentOffset: s.end.offset,
        );
  final text = _textOf(c, range);
  final indent = doc.indent.unit;
  final result = doc.language.id == 'xml'
      ? formatXml(text, indent: indent)
      : formatJson(text, indent: indent, compact: compact);
  final error = result.error;
  if (error != null) {
    final at = lineColumnAt(text, error.offset);
    final line = range.start.index + at.line;
    final column = at.line == 0 ? range.start.offset + at.column : at.column;
    c.selection = CodeLineSelection.collapsed(index: line, offset: column);
    c.makeCursorCenterIfInvisible();
    return (line: line, column: column, error: error);
  }
  if (result.text != text) {
    c.runRevocableOp(() => c.replaceSelection(result.text!, range));
    c.selection = CodeLineSelection.collapsed(index: range.start.index, offset: range.start.offset);
  }
  return null;
}

/// 커서 둘레의 낱말 (영문·숫자·_ 와 한글 등). 없으면 null.
(int, int)? _wordAt(String line, int offset) {
  bool word(int i) => i >= 0 && i < line.length && RegExp(r'[\wÀ-ɏͰ-ӿ぀-ヿ㐀-鿿가-힣]').hasMatch(line[i]);
  var start = offset, end = offset;
  if (!word(start) && !word(start - 1)) return null;
  while (word(start - 1)) {
    start--;
  }
  while (word(end)) {
    end++;
  }
  return start == end ? null : (start, end);
}

String _textOf(CodeLineEditingController c, CodeLineSelection s) {
  final lines = c.codeLines;
  final a = s.start, b = s.end;
  if (a.index == b.index) return lines[a.index].text.substring(a.offset, b.offset);
  return [
    lines[a.index].text.substring(a.offset),
    for (var i = a.index + 1; i < b.index; i++) lines[i].text,
    lines[b.index].text.substring(0, b.offset),
  ].join('\n');
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// 지금 선택을 접기와 상관없는 줄 번호로 받아 두고 접힌 곳을 모두 편다 — 접힌 줄을 건너뛰거나 엉뚱한 줄을 바꾸지 않게.
CodeLineSelection _selectionUnfolded(CodeLineEditingController c) {
  if (c.codeLines.lineCount == c.codeLines.length) return c.selection;
  final s = c.unfoldLineSelection;
  _unfold(c);
  return s;
}

/// 접힌 곳을 모두 편다. search_replace.dart 와 같은 방법.
void _unfold(CodeLineEditingController c) {
  for (var guard = 0; guard < 100000 && c.codeLines.lineCount != c.codeLines.length; guard++) {
    final lines = c.codeLines;
    var i = lines.length - 1;
    while (i >= 0 && !lines[i].chunkParent) {
      i--;
    }
    if (i < 0) return;
    c.expandChunk(i);
  }
}
