// 짝 괄호 찾기 (FEATURES.md S-07). Flutter 에 의존하지 않는다.
//
// 커서 바로 앞 글자가 괄호면 그것, 아니면 바로 뒤 글자. ( ) [ ] { } 의 짝을 깊이를 세며 찾는다.
// [marks] 를 주면 코드의 괄호는 문자열·주석 안의 괄호를 세지 않는다 (code_mask.dart). 커서의 괄호가 그 안에 있으면,
// 또는 [marks] 가 없으면 모두 센다 (Notepad++ 의 단순 모드와 같다).
// 찾는 글자 수는 [maxChars] 까지 — 커서를 옮길 때마다 부르므로 큰 문서에서도 멈추지 않게.

import 'code_mask.dart';

/// 괄호 한 쌍: 여는 것과 닫는 것의 (줄, 열).
class BracketPair {
  const BracketPair(this.openLine, this.openColumn, this.closeLine, this.closeColumn);

  final int openLine;
  final int openColumn;
  final int closeLine;
  final int closeColumn;

  @override
  bool operator ==(Object other) =>
      other is BracketPair &&
      other.openLine == openLine &&
      other.openColumn == openColumn &&
      other.closeLine == closeLine &&
      other.closeColumn == closeColumn;

  @override
  int get hashCode => Object.hash(openLine, openColumn, closeLine, closeColumn);

  @override
  String toString() => '($openLine:$openColumn, $closeLine:$closeColumn)';
}

const _open = '([{';
const _close = ')]}';

/// 커서([line], [column]) 둘레 괄호의 짝. 괄호가 없거나 짝이 없으면(또는 [maxChars] 안에 없으면) null.
/// [lineAt] 은 줄 글, [lineCount] 는 줄 수. [preferAfter] 면 뒤 글자를 먼저 본다 (짝으로 옮기기: 옮긴 뒤 커서가 괄호 앞에 있다).
BracketPair? matchBracket(
  int lineCount,
  String Function(int line) lineAt,
  int line,
  int column, {
  int maxChars = 200000,
  bool preferAfter = false,
  SyntaxMarks? marks,
}) {
  if (line < 0 || line >= lineCount) return null;
  final text = lineAt(line);
  for (final c in preferAfter ? [column, column - 1] : [column - 1, column]) {
    if (c < 0 || c >= text.length) continue;
    final ch = text[c];
    final open = _open.indexOf(ch), close = _close.indexOf(ch);
    if (open < 0 && close < 0) continue;
    final mask = marks == null ? null : CodeMask(marks, lineAt, line);
    // 문자열·주석 안의 괄호에서 시작하면 가리지 않는다.
    final skip = mask == null || mask.covers(line, c) ? null : mask.covers;
    if (open >= 0) {
      final end = _scanForward(lineCount, lineAt, line, c, _open[open], _close[open], maxChars, skip);
      return end == null ? null : BracketPair(line, c, end.$1, end.$2);
    }
    final start = _scanBackward(lineAt, line, c, _open[close], _close[close], maxChars, skip);
    return start == null ? null : BracketPair(start.$1, start.$2, line, c);
  }
  return null;
}

(int, int)? _scanForward(
  int lineCount,
  String Function(int) lineAt,
  int line,
  int column,
  String open,
  String close,
  int maxChars,
  bool Function(int line, int column)? skip,
) {
  var depth = 0, seen = 0;
  for (var l = line; l < lineCount; l++) {
    final text = lineAt(l);
    for (var c = l == line ? column : 0; c < text.length; c++) {
      if (++seen > maxChars) return null;
      final ch = text[c];
      if (ch != open && ch != close) continue;
      if (skip != null && skip(l, c)) continue;
      if (ch == open) {
        depth++;
      } else if (--depth == 0) {
        return (l, c);
      }
    }
  }
  return null;
}

(int, int)? _scanBackward(
  String Function(int) lineAt,
  int line,
  int column,
  String open,
  String close,
  int maxChars,
  bool Function(int line, int column)? skip,
) {
  var depth = 0, seen = 0;
  for (var l = line; l >= 0; l--) {
    final text = lineAt(l);
    for (var c = l == line ? column : text.length - 1; c >= 0; c--) {
      if (++seen > maxChars) return null;
      final ch = text[c];
      if (ch != open && ch != close) continue;
      if (skip != null && skip(l, c)) continue;
      if (ch == close) {
        depth++;
      } else if (--depth == 0) {
        return (l, c);
      }
    }
  }
  return null;
}
