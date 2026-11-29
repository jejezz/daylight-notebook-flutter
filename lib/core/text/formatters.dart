// 정렬(포맷): JSON, XML (FEATURES.md E-09). Flutter 에 의존하지 않는다.
//
// daylight-taskbench lib/editor/formatters.dart 의 formatJson 을 바탕으로 했다. 달라진 곳: jsonDecode → jsonEncode 를 거치지
// 않고 글자 조각(토큰)을 그대로 두고 사이의 공백만 바꾼다 — 편집기에서 정렬해도 값이 바뀌면 안 된다 (`1.50`→`1.5`,
// `1e5`→`100000.0`, 큰 정수의 자릿수, `"é"`→`é` 가 원본 방식에서는 바뀐다). 한 줄로 줄이기도 더했다.
// 실패는 번역된 문구가 아니라 위치와 종류로 돌려주고 화면이 번역한다. 끝의 줄바꿈 유무는 원본을 따른다.

/// 정렬 결과: 정렬된 글, 또는 실패.
class FormatResult {
  const FormatResult.ok(String this.text) : error = null;
  const FormatResult.failed(FormatError this.error) : text = null;

  final String? text;
  final FormatError? error;

  bool get ok => text != null;
}

enum FormatErrorKind {
  /// 그 자리에 올 수 없는 글자. [FormatError.found] 는 그 글자.
  unexpected,

  /// 글이 도중에 끝났다 (닫지 않은 괄호·문자열·태그).
  unexpectedEnd,

  /// XML 의 닫는 태그가 여는 태그와 다르다. [FormatError.found] 는 닫는 태그 이름, [FormatError.expected] 는 여는 태그.
  mismatchedTag,
}

class FormatError {
  const FormatError(this.kind, this.offset, {this.found = '', this.expected = ''});

  final FormatErrorKind kind;

  /// 글 안의 위치 (UTF-16).
  final int offset;
  final String found;
  final String expected;
}

// ── JSON ─────────────────────────────────────────────────

/// [text] 의 JSON 을 [indent] 로 정렬한다. [compact] 면 공백 없이 한 줄로.
/// 문자열·숫자·true/false/null 은 쓴 그대로다. JSON 이 아니면 실패.
FormatResult formatJson(String text, {String indent = '  ', bool compact = false}) {
  final p = _JsonPrinter(text, indent, compact);
  try {
    p.skipSpace();
    p.value(0);
    p.skipSpace();
    if (p.i < text.length) throw p.unexpected();
  } on FormatError catch (e) {
    return FormatResult.failed(e);
  }
  final out = p.out.toString();
  return FormatResult.ok(text.endsWith('\n') && !compact ? '$out\n' : out);
}

class _JsonPrinter {
  _JsonPrinter(this.s, this.indent, this.compact);

  final String s;
  final String indent;
  final bool compact;
  final out = StringBuffer();
  int i = 0;

  FormatError unexpected() => i >= s.length
      ? FormatError(FormatErrorKind.unexpectedEnd, s.length)
      : FormatError(FormatErrorKind.unexpected, i, found: s[i]);

  void skipSpace() {
    while (i < s.length) {
      final c = s.codeUnitAt(i);
      if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
        i++;
      } else {
        break;
      }
    }
  }

  void newline(int depth) {
    if (compact) return;
    out.write('\n');
    for (var d = 0; d < depth; d++) {
      out.write(indent);
    }
  }

  void value(int depth) {
    if (i >= s.length) throw unexpected();
    final c = s[i];
    switch (c) {
      case '{':
        container(depth, '{', '}', member: true);
      case '[':
        container(depth, '[', ']', member: false);
      case '"':
        string();
      default:
        literal();
    }
  }

  void container(int depth, String open, String close, {required bool member}) {
    out.write(open);
    i++;
    skipSpace();
    if (i < s.length && s[i] == close) {
      out.write(close);
      i++;
      return;
    }
    while (true) {
      newline(depth + 1);
      if (member) {
        if (i >= s.length || s[i] != '"') throw unexpected();
        string();
        skipSpace();
        if (i >= s.length || s[i] != ':') throw unexpected();
        out.write(compact ? ':' : ': ');
        i++;
        skipSpace();
      }
      value(depth + 1);
      skipSpace();
      if (i >= s.length) throw unexpected();
      if (s[i] == ',') {
        out.write(',');
        i++;
        skipSpace();
        continue;
      }
      if (s[i] == close) {
        newline(depth);
        out.write(close);
        i++;
        return;
      }
      throw unexpected();
    }
  }

  /// 문자열은 따옴표까지 그대로 옮긴다 (이스케이프도 그대로).
  void string() {
    final start = i;
    i++;
    while (i < s.length) {
      final c = s[i];
      if (c == r'\') {
        i += 2;
        continue;
      }
      if (c == '"') {
        i++;
        out.write(s.substring(start, i));
        return;
      }
      if (c == '\n') break;
      i++;
    }
    throw i >= s.length
        ? FormatError(FormatErrorKind.unexpectedEnd, s.length)
        : FormatError(FormatErrorKind.unexpected, i, found: s[i]);
  }

  static final _literal = RegExp(r'-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|true|false|null');

  void literal() {
    final m = _literal.matchAsPrefix(s, i);
    if (m == null) throw unexpected();
    out.write(m[0]);
    i = m.end;
  }
}

// ── XML ──────────────────────────────────────────────────

/// [text] 의 XML 을 [indent] 로 정렬한다. 태그·속성·주석·CDATA·처리 명령은 쓴 그대로 옮기고 그 사이 줄과 들여쓰기만 바꾼다.
/// 글만 든 요소(`<a>글</a>`)는 한 줄로 둔다. 글과 요소가 섞인 요소는 글의 앞뒤 공백을 걷고 각각 한 줄에 둔다.
/// 태그가 맞지 않으면 실패 (HTML 의 `<br>` 처럼 닫지 않는 태그도).
FormatResult formatXml(String text, {String indent = '  '}) {
  final List<_XmlNode> top;
  try {
    top = _XmlParser(text).document();
  } on FormatError catch (e) {
    return FormatResult.failed(e);
  }
  final out = StringBuffer();
  void write(_XmlNode n, int depth) {
    final pad = indent * depth;
    switch (n) {
      case _XmlText(:final text):
        out.writeln('$pad${text.trim()}');
      case _XmlRaw(:final raw):
        out.writeln('$pad$raw');
      case _XmlElement(:final open, :final close, :final children):
        if (close == null) {
          out.writeln('$pad$open');
        } else if (children.isEmpty) {
          out.writeln('$pad$open$close');
        } else if (children.length == 1 && children.single is _XmlText) {
          out.writeln('$pad$open${(children.single as _XmlText).text.trim()}$close');
        } else {
          out.writeln('$pad$open');
          for (final c in children) {
            write(c, depth + 1);
          }
          out.writeln('$pad$close');
        }
    }
  }

  for (final n in top) {
    write(n, 0);
  }
  var result = out.toString();
  if (!text.endsWith('\n')) result = result.substring(0, result.length - 1);
  return FormatResult.ok(result);
}

sealed class _XmlNode {}

final class _XmlText extends _XmlNode {
  _XmlText(this.text);
  final String text;
}

/// 주석, CDATA, `<?…?>`, `<!DOCTYPE …>`: 그대로.
final class _XmlRaw extends _XmlNode {
  _XmlRaw(this.raw);
  final String raw;
}

final class _XmlElement extends _XmlNode {
  _XmlElement(this.open, this.close, this.children);
  final String open;

  /// 스스로 닫는 태그(`<a/>`)면 null.
  final String? close;
  final List<_XmlNode> children;
}

class _XmlParser {
  _XmlParser(this.s);

  final String s;
  int i = 0;

  List<_XmlNode> document() {
    final nodes = <_XmlNode>[];
    while (i < s.length) {
      final n = node();
      if (n is _CloseTag) throw FormatError(FormatErrorKind.unexpected, n.at, found: '</${n.name}>');
      if (n is _XmlNode) nodes.add(n);
    }
    return nodes;
  }

  /// 다음 마디. 공백뿐인 글은 null. 닫는 태그는 [_CloseTag].
  Object? node() {
    if (s.startsWith('<', i)) {
      if (s.startsWith('<!--', i)) return _XmlRaw(until('-->'));
      if (s.startsWith('<![CDATA[', i)) return _XmlRaw(until(']]>'));
      if (s.startsWith('<?', i)) return _XmlRaw(until('?>'));
      if (s.startsWith('<!', i)) return _XmlRaw(tag());
      if (s.startsWith('</', i)) {
        final at = i;
        final raw = tag();
        return _CloseTag(_nameOf(raw.substring(2)), raw, at);
      }
      final at = i;
      final open = tag();
      if (open.endsWith('/>')) return _XmlElement(open, null, const []);
      final name = _nameOf(open.substring(1));
      if (name.isEmpty) throw FormatError(FormatErrorKind.unexpected, at, found: '<');
      final children = <_XmlNode>[];
      while (true) {
        if (i >= s.length) throw FormatError(FormatErrorKind.unexpectedEnd, s.length, expected: name);
        final n = node();
        if (n is _CloseTag) {
          if (n.name != name) {
            throw FormatError(FormatErrorKind.mismatchedTag, n.at, found: n.name, expected: name);
          }
          return _XmlElement(open, n.raw, children);
        }
        if (n is _XmlNode) children.add(n);
      }
    }
    final start = i;
    final next = s.indexOf('<', i);
    i = next < 0 ? s.length : next;
    final text = s.substring(start, i);
    return text.trim().isEmpty ? null : _XmlText(text);
  }

  /// [end] 까지 (포함).
  String until(String end) {
    final start = i;
    final at = s.indexOf(end, i);
    if (at < 0) throw FormatError(FormatErrorKind.unexpectedEnd, s.length, expected: end);
    i = at + end.length;
    return s.substring(start, i);
  }

  /// `<` 부터 `>` 까지. 속성 값 안의 `>` 는 건너뛴다.
  String tag() {
    final start = i;
    String? quote;
    for (i++; i < s.length; i++) {
      final c = s[i];
      if (quote != null) {
        if (c == quote) quote = null;
      } else if (c == '"' || c == "'") {
        quote = c;
      } else if (c == '>') {
        i++;
        return s.substring(start, i);
      }
    }
    throw FormatError(FormatErrorKind.unexpectedEnd, s.length, expected: '>');
  }

  static String _nameOf(String afterBracket) => RegExp(r'^[^\s/>]*').firstMatch(afterBracket)![0]!;
}

class _CloseTag {
  _CloseTag(this.name, this.raw, this.at);
  final String name;
  final String raw;
  final int at;
}
