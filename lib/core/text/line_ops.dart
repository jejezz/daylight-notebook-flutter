// 줄 작업과 대소문자·이름 표기 바꾸기 (FEATURES.md E-06, E-07). 글자만 다루는 순수 함수 — 편집기에 적용은
// lib/editor/edit_ops.dart. Flutter 에 의존하지 않는다.

/// 줄 묶음에 하는 작업.
enum LineOp {
  sortAscending,
  sortDescending,

  /// 대소문자를 가리지 않고 오름차순. 같으면 원래 순서.
  sortIgnoreCase,

  /// 처음 나온 것만 남긴다.
  removeDuplicates,

  /// 공백뿐인 줄도 빈 줄이다.
  removeEmpty,

  /// 줄 끝의 공백·탭.
  trimTrailing,

  /// 한 줄로: 둘째 줄부터 앞 공백을 걷고 공백 하나로 잇는다.
  join,

  /// 줄 묶음을 바로 아래에 한 번 더.
  duplicate,
}

/// [lines] 에 [op] 를 한 결과. 정렬은 안정 정렬이다 (같은 줄은 원래 순서).
List<String> applyLineOp(LineOp op, List<String> lines) {
  switch (op) {
    case LineOp.sortAscending:
      return _stableSorted(lines, (a, b) => a.compareTo(b));
    case LineOp.sortDescending:
      return _stableSorted(lines, (a, b) => b.compareTo(a));
    case LineOp.sortIgnoreCase:
      return _stableSorted(lines, (a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    case LineOp.removeDuplicates:
      final seen = <String>{};
      return [
        for (final l in lines)
          if (seen.add(l)) l,
      ];
    case LineOp.removeEmpty:
      return [
        for (final l in lines)
          if (l.trim().isNotEmpty) l,
      ];
    case LineOp.trimTrailing:
      return [for (final l in lines) l.replaceFirst(_trailing, '')];
    case LineOp.join:
      if (lines.length < 2) return [...lines];
      final out = StringBuffer(lines.first.replaceFirst(_trailing, ''));
      for (final l in lines.skip(1)) {
        final part = l.trim();
        if (part.isEmpty) continue;
        if (out.isNotEmpty) out.write(' ');
        out.write(part);
      }
      return [out.toString()];
    case LineOp.duplicate:
      return [...lines, ...lines];
  }
}

final _trailing = RegExp(r'[ \t]+$');

List<String> _stableSorted(List<String> lines, int Function(String a, String b) compare) {
  final indexed = [for (final (i, l) in lines.indexed) (i, l)];
  indexed.sort((x, y) {
    final c = compare(x.$2, y.$2);
    return c != 0 ? c : x.$1 - y.$1;
  });
  return [for (final (_, l) in indexed) l];
}

/// 글자에 하는 바꾸기.
enum TextCase {
  upper,
  lower,

  /// 낱말마다 첫 글자만 크게: "hello world" → "Hello World".
  title,
  camel,
  pascal,
  snake,
  kebab,

  /// SCREAMING_SNAKE.
  constant,
}

/// [text] 를 [kind] 로 바꾼다. 한글처럼 대소문자가 없는 글자는 그대로다.
/// 이름 표기(camel 등)는 줄마다 따로 하고, 낱말은 대소문자 경계·`_`·`-`·공백·`.`으로 나눈다 ("userIDValue" → user, ID, Value).
String changeCase(TextCase kind, String text) {
  switch (kind) {
    case TextCase.upper:
      return text.toUpperCase();
    case TextCase.lower:
      return text.toLowerCase();
    case TextCase.title:
      return text.replaceAllMapped(RegExp(r'[^\s]+'), (m) => _capitalize(m[0]!));
    case TextCase.camel:
    case TextCase.pascal:
    case TextCase.snake:
    case TextCase.kebab:
    case TextCase.constant:
      return text.split('\n').map((line) => _renameLine(kind, line)).join('\n');
  }
}

/// 앞뒤 공백은 남기고 가운데 이름만 바꾼다.
String _renameLine(TextCase kind, String line) {
  final m = RegExp(r'^(\s*)(.*?)(\s*)$').firstMatch(line)!;
  final words = splitWords(m[2]!);
  if (words.isEmpty) return line;
  final body = switch (kind) {
    TextCase.camel => [words.first.toLowerCase(), for (final w in words.skip(1)) _capitalize(w)].join(),
    TextCase.pascal => words.map(_capitalize).join(),
    TextCase.snake => words.map((w) => w.toLowerCase()).join('_'),
    TextCase.kebab => words.map((w) => w.toLowerCase()).join('-'),
    TextCase.constant => words.map((w) => w.toUpperCase()).join('_'),
    _ => m[2]!,
  };
  return '${m[1]}$body${m[3]}';
}

/// 이름을 낱말로: 구분자(`_` `-` `.` 공백)와 대소문자 경계에서 나눈다. 연속 대문자는 약어 하나로 본다
/// ("parseHTTPRequest" → parse, HTTP, Request). 숫자는 앞 낱말에 붙는다 ("utf8Decode" → utf8, Decode).
List<String> splitWords(String name) => [
  for (final part in name.split(RegExp(r'[\s_\-.]+')))
    for (final m in RegExp(r'[A-Z]+[0-9]*(?![a-z])|[A-Z]?[a-z]+[0-9]*|[0-9]+|[^\x00-\x7F]+').allMatches(part)) m[0]!,
];

String _capitalize(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase();
