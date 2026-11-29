// 문서 안 낱말 모음 — 단어 자동 완성(FEATURES.md E-08)의 후보. Flutter 에 의존하지 않는다.
// 낱말 글자는 찾기의 단어 단위와 같다: 영문·숫자·_, 라틴 확장·그리스·키릴·가나·한자·한글.

final _word = RegExp(r'[A-Za-z0-9_À-ɏͰ-ϿЀ-ӿ぀-ヿ㐀-鿿가-힣]+');

/// 낱말 글자인지 (한 UTF-16 단위).
bool isWordUnit(int u) =>
    (u >= 0x30 && u <= 0x39) ||
    (u >= 0x41 && u <= 0x5A) ||
    (u >= 0x61 && u <= 0x7A) ||
    u == 0x5F ||
    (u >= 0xC0 && u <= 0x24F) ||
    (u >= 0x370 && u <= 0x4FF) ||
    (u >= 0x3040 && u <= 0x30FF) ||
    (u >= 0x3400 && u <= 0x9FFF) ||
    (u >= 0xAC00 && u <= 0xD7A3);

class WordIndex {
  WordIndex._(this._counts);

  /// [text] 의 낱말을 센다. [minLength] 보다 짧은 낱말과 숫자로만 된 낱말은 뺀다.
  factory WordIndex.fromText(String text, {int minLength = 3}) {
    final counts = <String, int>{};
    for (final m in _word.allMatches(text)) {
      final w = m[0]!;
      if (w.length < minLength || _digitsOnly(w)) continue;
      counts[w] = (counts[w] ?? 0) + 1;
    }
    return WordIndex._(counts);
  }

  static const empty = _EmptyWordIndex();

  final Map<String, int> _counts;

  int get length => _counts.length;
  int countOf(String word) => _counts[word] ?? 0;

  /// [prefix] 로 시작하는 낱말 (대소문자는 가리지 않는다). 많이 나온 순, 같으면 대소문자가 같은 것 먼저, 그다음 짧은 순.
  /// [prefix] 와 같은 낱말은 뺀다. [skipOnce] 는 지금 쓰는 낱말: 한 번만 나왔으면(지금 쓰는 그것뿐이면) 뺀다.
  List<String> complete(String prefix, {int limit = 8, String? skipOnce}) {
    if (prefix.isEmpty) return const [];
    final lower = prefix.toLowerCase();
    final found = <String>[
      for (final w in _counts.keys)
        if (w.length > prefix.length && w.toLowerCase().startsWith(lower) && !(w == skipOnce && _counts[w] == 1)) w,
    ];
    found.sort((a, b) {
      final byCount = _counts[b]! - _counts[a]!;
      if (byCount != 0) return byCount;
      final aSame = a.startsWith(prefix) ? 0 : 1, bSame = b.startsWith(prefix) ? 0 : 1;
      if (aSame != bSame) return aSame - bSame;
      final byLength = a.length - b.length;
      return byLength != 0 ? byLength : a.compareTo(b);
    });
    return found.length > limit ? found.sublist(0, limit) : found;
  }

  static bool _digitsOnly(String w) {
    for (var i = 0; i < w.length; i++) {
      final u = w.codeUnitAt(i);
      if (u < 0x30 || u > 0x39) return false;
    }
    return true;
  }
}

class _EmptyWordIndex implements WordIndex {
  const _EmptyWordIndex();

  @override
  Map<String, int> get _counts => const {};
  @override
  int get length => 0;
  @override
  int countOf(String word) => 0;
  @override
  List<String> complete(String prefix, {int limit = 8, String? skipOnce}) => const [];
}

/// 줄 [line] 의 [offset] 바로 앞에서 끝나는 낱말 (지금 쓰는 낱말). 커서 바로 뒤가 낱말 글자면(낱말 가운데) null.
String? wordBefore(String line, int offset) {
  if (offset < line.length && isWordUnit(line.codeUnitAt(offset))) return null;
  var start = offset;
  while (start > 0 && isWordUnit(line.codeUnitAt(start - 1))) {
    start--;
  }
  return start == offset ? null : line.substring(start, offset);
}
