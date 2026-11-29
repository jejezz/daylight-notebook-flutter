// JSON·XML 트리 (FEATURES.md W-06). Flutter 에 의존하지 않는다. formatters.dart 의 정렬기와 같은 방식으로 읽되
// (값은 쓴 그대로, 실패는 위치와 종류), 정렬된 글 대신 마디 나무를 만든다. 마디마다 원문 위치가 있어 "원문으로" 간다.

import 'dart:convert';

import 'formatters.dart';

enum TreeKind { object, array, string, number, boolean, nul, element, attribute, text, raw }

class TreeNode {
  TreeNode(this.kind, {this.name, this.value, required this.offset});

  final TreeKind kind;

  /// JSON: 멤버 이름 (배열 항목은 null). XML: 태그·속성 이름.
  final String? name;

  /// 값: JSON 문자열은 이스케이프를 푼 글, 숫자·true/false/null 은 쓴 그대로. XML 속성 값·글·주석.
  final String? value;

  /// 원문 위치 (UTF-16).
  final int offset;

  final List<TreeNode> children = [];
  TreeNode? parent;

  /// 같은 부모 안의 자리 (JSON 배열 [i]) — XML 은 같은 이름 형제 안의 차례 (1부터).
  int index = 0;

  /// XML 에서 같은 이름의 형제가 둘 이상인지 (경로에 [n] 을 붙일지).
  bool repeated = false;

  void add(TreeNode child) {
    child.parent = this;
    children.add(child);
  }

  bool get isContainer => kind == TreeKind.object || kind == TreeKind.array || kind == TreeKind.element;
}

class TreeResult {
  const TreeResult.ok(TreeNode this.root) : error = null;
  const TreeResult.failed(FormatError this.error) : root = null;

  final TreeNode? root;
  final FormatError? error;
}

// ── JSON ─────────────────────────────────────────────────

TreeResult parseJsonTree(String text) {
  final p = _JsonTree(text);
  try {
    p.space();
    final root = p.value(null);
    p.space();
    if (p.i < text.length) throw p.unexpected();
    return TreeResult.ok(root);
  } on FormatError catch (e) {
    return TreeResult.failed(e);
  }
}

class _JsonTree {
  _JsonTree(this.s);

  final String s;
  int i = 0;

  FormatError unexpected() => i >= s.length
      ? FormatError(FormatErrorKind.unexpectedEnd, s.length)
      : FormatError(FormatErrorKind.unexpected, i, found: s[i]);

  void space() {
    while (i < s.length) {
      final c = s.codeUnitAt(i);
      if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
        i++;
      } else {
        break;
      }
    }
  }

  TreeNode value(String? name) {
    if (i >= s.length) throw unexpected();
    final at = i;
    switch (s[i]) {
      case '{':
        final node = TreeNode(TreeKind.object, name: name, offset: at);
        i++;
        space();
        if (i < s.length && s[i] == '}') {
          i++;
          return node;
        }
        while (true) {
          if (i >= s.length || s[i] != '"') throw unexpected();
          final key = string();
          space();
          if (i >= s.length || s[i] != ':') throw unexpected();
          i++;
          space();
          node.add(value(key)..index = node.children.length);
          space();
          if (i < s.length && s[i] == ',') {
            i++;
            space();
            continue;
          }
          if (i < s.length && s[i] == '}') {
            i++;
            return node;
          }
          throw unexpected();
        }
      case '[':
        final node = TreeNode(TreeKind.array, name: name, offset: at);
        i++;
        space();
        if (i < s.length && s[i] == ']') {
          i++;
          return node;
        }
        while (true) {
          node.add(value(null)..index = node.children.length);
          space();
          if (i < s.length && s[i] == ',') {
            i++;
            space();
            continue;
          }
          if (i < s.length && s[i] == ']') {
            i++;
            return node;
          }
          throw unexpected();
        }
      case '"':
        return TreeNode(TreeKind.string, name: name, value: string(), offset: at);
      default:
        final m = _literal.matchAsPrefix(s, i);
        if (m == null) throw unexpected();
        i = m.end;
        final raw = m[0]!;
        final kind = switch (raw) {
          'true' || 'false' => TreeKind.boolean,
          'null' => TreeKind.nul,
          _ => TreeKind.number,
        };
        return TreeNode(kind, name: name, value: raw, offset: at);
    }
  }

  static final _literal = RegExp(r'-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|true|false|null');

  /// 따옴표 문자열을 읽어 이스케이프를 푼 글을 돌려준다.
  String string() {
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
        try {
          return jsonDecode(s.substring(start, i)) as String;
        } on FormatException {
          throw FormatError(FormatErrorKind.unexpected, start, found: '"');
        }
      }
      if (c == '\n') break;
      i++;
    }
    throw i >= s.length
        ? FormatError(FormatErrorKind.unexpectedEnd, s.length)
        : FormatError(FormatErrorKind.unexpected, i, found: s[i]);
  }
}

/// `$.a.b[0]["이름 있는 키"]` (JSONPath).
String jsonPathOf(TreeNode node) {
  final parts = <String>[];
  for (TreeNode? n = node; n != null && n.parent != null; n = n.parent) {
    if (n.parent!.kind == TreeKind.array) {
      parts.add('[${n.index}]');
    } else {
      final key = n.name ?? '';
      parts.add(RegExp(r'^[A-Za-z_$][A-Za-z0-9_$]*$').hasMatch(key) ? '.$key' : '[${jsonEncode(key)}]');
    }
  }
  return '\$${parts.reversed.join()}';
}

// ── XML ──────────────────────────────────────────────────

/// XML 문서를 나무로. 맨 위는 이름 없는 element 마디(문서)이고 그 아래에 뿌리 요소·주석·처리 명령이 있다.
/// 요소 아래에는 속성들이 먼저, 그다음 자식 요소·글·주석·CDATA.
TreeResult parseXmlTree(String text) {
  final p = _XmlTree(text);
  final doc = TreeNode(TreeKind.element, offset: 0);
  try {
    while (p.i < text.length) {
      final n = p.node();
      if (n is _Close) throw FormatError(FormatErrorKind.unexpected, n.at, found: '</${n.name}>');
      if (n is TreeNode) doc.add(n);
    }
  } on FormatError catch (e) {
    return TreeResult.failed(e);
  }
  _numberSiblings(doc);
  return TreeResult.ok(doc);
}

void _numberSiblings(TreeNode node) {
  final counts = <String, int>{};
  for (final c in node.children) {
    if (c.kind == TreeKind.element) counts[c.name!] = (counts[c.name!] ?? 0) + 1;
  }
  final seen = <String, int>{};
  for (final c in node.children) {
    if (c.kind == TreeKind.element) {
      c.index = seen[c.name!] = (seen[c.name!] ?? 0) + 1;
      c.repeated = counts[c.name!]! > 1;
      _numberSiblings(c);
    }
  }
}

class _Close {
  _Close(this.name, this.at);
  final String name;
  final int at;
}

class _XmlTree {
  _XmlTree(this.s);

  final String s;
  int i = 0;

  Object? node() {
    final at = i;
    if (s.startsWith('<', i)) {
      if (s.startsWith('<!--', i)) {
        final raw = until('-->');
        return TreeNode(TreeKind.raw, name: '#comment', value: raw.substring(4, raw.length - 3).trim(), offset: at);
      }
      if (s.startsWith('<![CDATA[', i)) {
        final raw = until(']]>');
        return TreeNode(TreeKind.text, name: '#cdata', value: raw.substring(9, raw.length - 3), offset: at);
      }
      if (s.startsWith('<?', i)) return TreeNode(TreeKind.raw, name: '#pi', value: until('?>'), offset: at);
      if (s.startsWith('<!', i)) return TreeNode(TreeKind.raw, name: '#doctype', value: tag(), offset: at);
      if (s.startsWith('</', i)) return _Close(_nameOf(tag().substring(2)), at);
      final open = tag();
      final name = _nameOf(open.substring(1));
      if (name.isEmpty) throw FormatError(FormatErrorKind.unexpected, at, found: '<');
      final element = TreeNode(TreeKind.element, name: name, offset: at);
      for (final m in _attribute.allMatches(open, 1 + name.length)) {
        element.add(
          TreeNode(TreeKind.attribute, name: m[1], value: _unescape(m[3] ?? m[4] ?? ''), offset: at + m.start),
        );
      }
      if (open.endsWith('/>')) return element;
      while (true) {
        if (i >= s.length) throw FormatError(FormatErrorKind.unexpectedEnd, s.length, expected: name);
        final n = node();
        if (n is _Close) {
          if (n.name != name) throw FormatError(FormatErrorKind.mismatchedTag, n.at, found: n.name, expected: name);
          return element;
        }
        if (n is TreeNode) element.add(n);
      }
    }
    final next = s.indexOf('<', i);
    i = next < 0 ? s.length : next;
    final text = s.substring(at, i).trim();
    return text.isEmpty ? null : TreeNode(TreeKind.text, name: '#text', value: _unescape(text), offset: at);
  }

  static final _attribute = RegExp(r'''([^\s=/>]+)\s*=\s*("([^"]*)"|'([^']*)')''');

  String until(String end) {
    final start = i;
    final at = s.indexOf(end, i);
    if (at < 0) throw FormatError(FormatErrorKind.unexpectedEnd, s.length, expected: end);
    i = at + end.length;
    return s.substring(start, i);
  }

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

  static String _unescape(String s) => s.contains('&')
      ? s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|lt|gt|amp|quot|apos);'), (m) {
          final e = m[1]!;
          if (e.startsWith('#x')) return String.fromCharCode(int.parse(e.substring(2), radix: 16));
          if (e.startsWith('#')) return String.fromCharCode(int.parse(e.substring(1)));
          return const {'lt': '<', 'gt': '>', 'amp': '&', 'quot': '"', 'apos': "'"}[e]!;
        })
      : s;
}

/// `/catalog/book[2]/@id` (XPath). 같은 이름의 형제가 있을 때만 [n] 을 붙인다.
String xmlPathOf(TreeNode node) {
  final parts = <String>[];
  for (TreeNode? n = node; n != null && n.parent != null; n = n.parent) {
    parts.add(switch (n.kind) {
      TreeKind.attribute => '@${n.name}',
      TreeKind.element => n.repeated ? '${n.name}[${n.index}]' : n.name!,
      TreeKind.text => 'text()',
      _ => n.name == '#comment' ? 'comment()' : 'node()',
    });
  }
  return '/${parts.reversed.join('/')}';
}
