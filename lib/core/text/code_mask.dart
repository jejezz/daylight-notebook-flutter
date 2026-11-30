// 문자열·주석 안인지 가리기 (FEATURES.md S-07: 짝 괄호가 그 안의 괄호를 세지 않게). Flutter 에 의존하지 않는다.
//
// 문법 분석이 아니라 따옴표와 주석 표시만 따라가는 가벼운 판별이다. 정확하지 않은 곳(정규식 리터럴, 문자열 보간)이
// 있어도 한 줄 문자열은 줄 끝에서 끝나므로 그 줄을 넘어 틀리지 않는다. 문서 처음부터가 아니라 [CodeMask.window]
// 줄 앞에서부터 "코드"라고 보고 따라간다 — 커서를 옮길 때마다 큰 문서를 다 읽지 않게.

/// 문자열의 여닫는 표시. [multiline] 이면 줄을 넘는다.
class QuoteRule {
  const QuoteRule(this.open, {String? close, this.multiline = false, this.escapes = true}) : close = close ?? open;

  final String open;
  final String close;
  final bool multiline;

  /// `\` 로 닫는 표시를 피할 수 있다.
  final bool escapes;
}

/// 한 언어의 문자열·주석 표시.
class SyntaxMarks {
  const SyntaxMarks({this.line = const [], this.block, this.quotes = const [], this.lineNeedsSpace = false});

  final List<String> line;
  final (String, String)? block;

  /// 긴 표시가 앞에 와야 한다 (`"""` 이 `"` 보다 먼저).
  final List<QuoteRule> quotes;

  /// 줄 주석 표시 앞이 빈칸이거나 줄 처음이어야 한다 (셸의 `${#name}` 은 주석이 아니다).
  final bool lineNeedsSpace;
}

const _double = QuoteRule('"');
const _single = QuoteRule("'");
const _template = QuoteRule('`', multiline: true);
const _triples = [QuoteRule('"""', multiline: true), QuoteRule("'''", multiline: true)];

const _cLike = SyntaxMarks(line: ['//'], block: ('/*', '*/'), quotes: [_double, _single]);

/// 언어 id(lib/editor/file_language.dart)의 표시. 모르거나 따옴표가 글의 일부인 언어(일반 텍스트, Markdown, XML,
/// YAML)는 null — 모든 괄호를 센다.
SyntaxMarks? syntaxMarksFor(String languageId) => switch (languageId) {
  'cpp' || 'csharp' || 'java' || 'kotlin' || 'swift' || 'gradle' || 'php' || 'scss' => _cLike,
  'dart' => const SyntaxMarks(line: ['//'], block: ('/*', '*/'), quotes: [..._triples, _double, _single]),
  'javascript' || 'typescript' => const SyntaxMarks(
    line: ['//'],
    block: ('/*', '*/'),
    quotes: [_double, _single, _template],
  ),
  'go' => const SyntaxMarks(
    line: ['//'],
    block: ('/*', '*/'),
    quotes: [_double, _single, QuoteRule('`', multiline: true, escapes: false)],
  ),
  // Rust 의 `'a` 는 수명이라 작은따옴표를 문자열로 보지 않는다.
  'rust' => const SyntaxMarks(line: ['//'], block: ('/*', '*/'), quotes: [_double]),
  'css' => const SyntaxMarks(block: ('/*', '*/'), quotes: [_double, _single]),
  'json' => _cLike,
  'python' => const SyntaxMarks(line: ['#'], quotes: [..._triples, _double, _single]),
  'ruby' => const SyntaxMarks(line: ['#'], quotes: [_double, _single], lineNeedsSpace: true),
  'bash' => const SyntaxMarks(
    line: ['#'],
    quotes: [_double, QuoteRule("'", escapes: false)],
    lineNeedsSpace: true,
  ),
  'powershell' => const SyntaxMarks(line: ['#'], block: ('<#', '#>'), quotes: [_double, _single], lineNeedsSpace: true),
  'sql' => const SyntaxMarks(line: ['--'], block: ('/*', '*/'), quotes: [_single, _double]),
  'lua' => const SyntaxMarks(line: ['--'], block: ('--[[', ']]'), quotes: [_double, _single]),
  _ => null,
};

/// 줄 목록의 (줄, 칸)이 문자열·주석 안인지. 물은 줄까지만 따라가며 결과를 기억한다 — 글이 바뀌면 새로 만든다.
class CodeMask {
  CodeMask(this.marks, this.lineAt, int around) : _first = around > window ? around - window : 0;

  /// 물은 곳 앞으로 이만큼의 줄부터 따라간다.
  static const window = 3000;

  final SyntaxMarks marks;
  final String Function(int line) lineAt;
  final int _first;

  /// [_first] 줄부터의 가려진 구간들.
  final _spans = <List<(int, int)>>[];

  /// 지금까지 따라간 줄 끝에서 열려 있는 것: 닫는 표시와 escape 여부. 코드면 null.
  (String, bool)? _open;

  /// [line] 줄 [column] 칸의 글자가 문자열·주석 안인지. [window] 보다 앞 줄은 코드로 본다.
  bool covers(int line, int column) {
    if (line < _first) return false;
    while (_first + _spans.length <= line) {
      _spans.add(_scan(lineAt(_first + _spans.length)));
    }
    for (final (from, to) in _spans[line - _first]) {
      if (column >= from && column < to) return true;
    }
    return false;
  }

  List<(int, int)> _scan(String text) {
    final spans = <(int, int)>[];
    var i = 0;
    var from = 0;
    while (i < text.length) {
      if (_open case (final close, final escapes)) {
        if (escapes && text.codeUnitAt(i) == 0x5C) {
          i += 2;
        } else if (text.startsWith(close, i)) {
          i += close.length;
          spans.add((from, i));
          _open = null;
        } else {
          i++;
        }
        continue;
      }
      final block = marks.block;
      // 블록 주석을 먼저: Lua 의 `--[[` 는 줄 주석 `--` 로도 시작한다.
      if (block != null && text.startsWith(block.$1, i)) {
        _open = (block.$2, false);
        from = i;
        i += block.$1.length;
        continue;
      }
      final comment = marks.line.any(
        (m) => text.startsWith(m, i) && (!marks.lineNeedsSpace || i == 0 || text[i - 1] == ' ' || text[i - 1] == '\t'),
      );
      if (comment) {
        spans.add((i, text.length));
        return spans;
      }
      QuoteRule? quote;
      for (final q in marks.quotes) {
        if (text.startsWith(q.open, i)) {
          quote = q;
          break;
        }
      }
      if (quote == null) {
        i++;
        continue;
      }
      _open = (quote.close, quote.escapes);
      from = i;
      i += quote.open.length;
    }
    if (_open case (final close, _)) {
      spans.add((from, text.length));
      // 한 줄 문자열은 줄 끝에서 끝난다.
      final multiline = close == marks.block?.$2 || marks.quotes.any((q) => q.multiline && q.close == close);
      if (!multiline) _open = null;
    }
    return spans;
  }
}
