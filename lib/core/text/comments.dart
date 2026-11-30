// 주석 전환 (FEATURES.md E-03). 글 바꾸기만 한다 (Flutter 의존 없음) — 편집기에 적용하는 것은 lib/editor/edit_ops.dart.
//
// - 줄 주석(Ctrl+/): 고른 줄이 모두 주석이면 풀고, 하나라도 아니면 모두 붙인다. 표시는 가장 얕은 들여쓰기 자리에
//   `표시 + 빈칸`. 빈 줄은 그대로 두되, 고른 줄이 모두 비었으면 붙인다. 풀 때는 뒤의 빈칸 하나도 지운다.
// - 줄 주석이 없는 언어(XML·CSS·Markdown)의 줄 주석은 고른 줄들을 블록 주석 하나로 감싸고 푼다.
// - 블록 주석(Ctrl+Shift+/): 고른 글을 감싸고, 이미 감싼 것(고른 글 안이나 바로 바깥)이면 푼다. 고른 글이 없으면
//   지금 줄. 블록 주석이 없는 언어는 아무것도 하지 않는다.

import 'dart:math' as math;

class CommentStyle {
  const CommentStyle({this.line, this.block, this.aliases = const [], this.ignoreCase = false});

  /// 줄 주석 표시 (`//`).
  final String? line;

  /// 블록 주석의 여는 표시와 닫는 표시.
  final (String, String)? block;

  /// 풀 때만 알아보는 다른 줄 주석 표시 (Batch 의 `::`).
  final List<String> aliases;

  /// 표시의 대소문자를 가리지 않는다 (Batch 의 `rem`).
  final bool ignoreCase;
}

const _cStyle = CommentStyle(line: '//', block: ('/*', '*/'));
const _hash = CommentStyle(line: '#');
const _markup = CommentStyle(block: ('<!--', '-->'));

/// 언어 id(lib/editor/file_language.dart)와 파일 이름의 주석 표시. 주석이 없으면 null.
CommentStyle? commentStyleFor(String languageId, {String? fileName}) {
  final name = fileName?.toLowerCase() ?? '';
  return switch (languageId) {
    'dart' || 'cpp' || 'csharp' || 'java' || 'javascript' || 'typescript' || 'kotlin' || 'swift' || 'gradle' ||
    'go' || 'rust' || 'php' || 'scss' => _cStyle,
    // JSON 에는 주석이 없다. `.jsonc` 만.
    'json' => name.endsWith('.jsonc') ? _cStyle : null,
    'css' => const CommentStyle(block: ('/*', '*/')),
    'xml' || 'markdown' => _markup,
    'python' => _hash,
    'bash' || 'ruby' || 'perl' || 'yaml' || 'properties' || 'makefile' || 'cmake' || 'dockerfile' || 'nginx' => _hash,
    'powershell' => const CommentStyle(line: '#', block: ('<#', '#>')),
    // INI 는 `;`, TOML 은 `#` (둘이 한 언어 id).
    'ini' => name.endsWith('.toml') || name == '.gitconfig' || name == '.editorconfig'
        ? _hash
        : const CommentStyle(line: ';', aliases: ['#']),
    'sql' => const CommentStyle(line: '--', block: ('/*', '*/')),
    'lua' => const CommentStyle(line: '--', block: ('--[[', ']]')),
    'dos' => const CommentStyle(line: 'REM', aliases: ['::'], ignoreCase: true),
    _ => null,
  };
}

/// 바꾼 줄들과 선택. 선택의 위치는 [toggleComment] 에 준 줄 목록 안의 (줄, 칸).
class CommentEdit {
  const CommentEdit(this.lines, this.base, this.extent);

  final List<String> lines;
  final (int, int) base;
  final (int, int) extent;
}

/// [lines] 전체에서 [base]–[extent] 선택에 주석을 전환한다. [block] 이면 블록 주석. 바꿀 수 없으면 null.
CommentEdit? toggleComment(
  CommentStyle style,
  List<String> lines,
  (int, int) base,
  (int, int) extent, {
  bool block = false,
}) {
  final forward = base.$1 < extent.$1 || (base.$1 == extent.$1 && base.$2 <= extent.$2);
  final start = forward ? base : extent;
  final end = forward ? extent : base;
  final collapsed = start == end;
  // 선택이 다음 줄 맨 앞에서 끝나면 그 줄은 대상이 아니다.
  final last = !collapsed && end.$2 == 0 && end.$1 > start.$1 ? end.$1 - 1 : end.$1;

  if (!block && style.line != null) return _toggleLines(style, lines, start, last, base, extent);
  final marks = style.block;
  if (marks == null) return null;
  if (!block || collapsed) return _toggleWholeLines(marks, lines, start.$1, last, base, extent);
  return _toggleRange(marks, lines, start, end, forward);
}

int _indentOf(String line) => line.length - line.trimLeft().length;

/// [line] 의 들여쓰기 뒤에 붙은 줄 주석 표시. 없으면 null.
String? _markerOn(CommentStyle style, String line) {
  final rest = line.trimLeft();
  for (final mark in [style.line!, ...style.aliases]) {
    if (rest.length < mark.length) continue;
    final head = rest.substring(0, mark.length);
    final same = style.ignoreCase ? head.toLowerCase() == mark.toLowerCase() : head == mark;
    if (!same) continue;
    // `REM` 처럼 낱말인 표시는 뒤가 빈칸이거나 줄 끝이어야 한다 (`remove` 는 주석이 아니다).
    final word = RegExp(r'^[A-Za-z]+$').hasMatch(mark);
    if (word && rest.length > mark.length && rest[mark.length] != ' ' && rest[mark.length] != '\t') continue;
    return head;
  }
  return null;
}

CommentEdit _toggleLines(
  CommentStyle style,
  List<String> lines,
  (int, int) start,
  int last,
  (int, int) base,
  (int, int) extent,
) {
  final first = start.$1;
  final result = [...lines];
  final filled = [for (var i = first; i <= last; i++) if (lines[i].trim().isNotEmpty) i];
  final targets = filled.isEmpty ? [for (var i = first; i <= last; i++) i] : filled;
  final uncomment = filled.isNotEmpty && filled.every((i) => _markerOn(style, lines[i]) != null);

  // 줄마다 (바뀐 자리, 늘어난 글자 수; 지웠으면 음수).
  final changes = <int, (int, int)>{};
  if (uncomment) {
    for (final i in targets) {
      final line = lines[i];
      final at = _indentOf(line);
      var length = _markerOn(style, line)!.length;
      if (at + length < line.length && line[at + length] == ' ') length++;
      result[i] = line.replaceRange(at, at + length, '');
      changes[i] = (at, -length);
    }
  } else {
    final at = targets.map((i) => _indentOf(lines[i])).reduce(math.min);
    final mark = '${style.line} ';
    for (final i in targets) {
      result[i] = lines[i].replaceRange(at, at, mark);
      changes[i] = (at, mark.length);
    }
  }

  (int, int) moved((int, int) p) {
    final change = changes[p.$1];
    if (change == null) return p;
    final (at, delta) = change;
    if (p.$2 < at) return p;
    // 고른 글의 앞 끝이 표시를 붙이는 자리면 그대로: 붙인 표시까지 선택에 남는다.
    if (delta > 0 && p.$2 == at && p == start && base != extent) return p;
    // 붙일 때는 표시 자리의 커서도 표시 뒤로, 지울 때 지운 글 안의 커서는 지운 자리로.
    return (p.$1, math.max(at, p.$2 + delta));
  }

  return CommentEdit(result, moved(base), moved(extent));
}

/// [first]–[last] 줄을 블록 주석 하나로 감싸거나 푼다.
CommentEdit _toggleWholeLines(
  (String, String) marks,
  List<String> lines,
  int first,
  int last,
  (int, int) base,
  (int, int) extent,
) {
  final (open, close) = marks;
  final result = [...lines];
  final head = lines[first];
  final indent = _indentOf(head);
  final wrapped = head.trimLeft().startsWith(open) && lines[last].trimRight().endsWith(close);
  // 한 줄에서 여는 표시와 닫는 표시가 겹치면 감싼 것이 아니다.
  final enough = first != last || head.trim().length >= open.length + close.length;

  var openDelta = 0;
  if (wrapped && enough) {
    var openLength = open.length;
    if (indent + openLength < head.length && head[indent + openLength] == ' ') openLength++;
    result[first] = head.replaceRange(indent, indent + openLength, '');
    openDelta = -openLength;
    final tail = result[last];
    var from = tail.trimRight().length - close.length;
    final to = from + close.length;
    if (from > 0 && tail[from - 1] == ' ') from--;
    result[last] = tail.replaceRange(from, to, '');
  } else {
    result[first] = head.replaceRange(indent, indent, '$open ');
    openDelta = open.length + 1;
    result[last] = '${result[last]} $close';
  }

  (int, int) moved((int, int) p) {
    var column = p.$2;
    if (p.$1 == first && column >= indent) column = math.max(indent, column + openDelta);
    return (p.$1, column.clamp(0, result[p.$1].length));
  }

  return CommentEdit(result, moved(base), moved(extent));
}

/// 고른 글을 감싸거나 푼다. 결과는 표시를 뺀 원래 글을 고른 상태다.
CommentEdit _toggleRange(
  (String, String) marks,
  List<String> lines,
  (int, int) start,
  (int, int) end,
  bool forward,
) {
  final (open, close) = marks;
  final result = [...lines];
  final head = lines[start.$1], tail = lines[end.$1];
  (int, int) from = start, to = end;

  bool at(String line, int index, String mark) => index >= 0 && line.startsWith(mark, index);

  // 고른 글 바로 바깥의 표시 (빈칸 하나 허용).
  int? outerOpen, outerClose;
  for (final gap in [1, 0]) {
    final i = start.$2 - open.length - gap;
    if (outerOpen == null && at(head, i, open) && (gap == 0 || head[start.$2 - 1] == ' ')) outerOpen = i;
    final j = end.$2 + gap;
    if (outerClose == null && at(tail, j, close) && (gap == 0 || tail[end.$2] == ' ')) outerClose = j;
  }
  final inner = at(head, start.$2, open) &&
      at(tail, end.$2 - close.length, close) &&
      (start.$1 != end.$1 || end.$2 - start.$2 >= open.length + close.length);

  /// 닫는 쪽을 먼저 고친다 — 같은 줄이면 앞쪽 칸이 밀리지 않는다.
  void replace(int line, int a, int b, String text) => result[line] = result[line].replaceRange(a, b, text);

  if (inner) {
    var closeFrom = end.$2 - close.length;
    if (closeFrom > 0 && tail[closeFrom - 1] == ' ') closeFrom--;
    var openTo = start.$2 + open.length;
    if (openTo < head.length && head[openTo] == ' ') openTo++;
    if (start.$1 == end.$1) closeFrom = math.max(closeFrom, openTo);
    replace(end.$1, closeFrom, end.$2, '');
    replace(start.$1, start.$2, openTo, '');
    to = (end.$1, start.$1 == end.$1 ? closeFrom - (openTo - start.$2) : closeFrom);
  } else if (outerOpen != null && outerClose != null) {
    replace(end.$1, end.$2, outerClose + close.length, '');
    replace(start.$1, outerOpen, start.$2, '');
    final removed = start.$2 - outerOpen;
    from = (start.$1, outerOpen);
    to = (end.$1, start.$1 == end.$1 ? end.$2 - removed : end.$2);
  } else {
    replace(end.$1, end.$2, end.$2, ' $close');
    replace(start.$1, start.$2, start.$2, '$open ');
    final added = open.length + 1;
    from = (start.$1, start.$2 + added);
    to = (end.$1, start.$1 == end.$1 ? end.$2 + added : end.$2);
  }
  return CommentEdit(result, forward ? from : to, forward ? to : from);
}
