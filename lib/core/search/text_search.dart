// 글 안의 일치를 줄 단위로 모은다 (Q-04 결과 목록, Q-05·Q-06). 줄 위치는 앞에서부터 한 번만 따라간다 —
// 일치마다 첫 줄부터 세면 일치 수 × 줄 수가 된다 (포크 P4 와 같은 함정).

/// 한 줄의 일치들. [preview] 는 줄의 일부일 수 있다 (긴 줄은 첫 일치 둘레만): [previewStart] 는 줄 안에서 그 시작.
class LineHit {
  const LineHit({required this.line, required this.preview, required this.previewStart, required this.spans});

  /// 0부터 센 줄.
  final int line;
  final String preview;
  final int previewStart;

  /// 줄 안의 (시작, 길이), UTF-16 단위. 여러 줄에 걸친 일치는 이 줄 끝까지만 적는다.
  final List<(int start, int length)> spans;

  Map<String, Object> toJson() => {
    'l': line,
    'p': preview,
    's': previewStart,
    'm': [
      for (final (s, n) in spans) ...[s, n],
    ],
  };

  static LineHit fromJson(Map<Object?, Object?> j) {
    final m = (j['m']! as List).cast<int>();
    return LineHit(
      line: j['l']! as int,
      preview: j['p']! as String,
      previewStart: j['s']! as int,
      spans: [for (var i = 0; i + 1 < m.length; i += 2) (m[i], m[i + 1])],
    );
  }
}

/// 보여 줄 줄 길이. 넘으면 첫 일치 앞 [_previewLead] 자부터 자른다.
const _previewMax = 300;
const _previewLead = 60;

/// [text] (줄끝은 LF) 에서 [re] 의 일치를 줄별로. 빈 일치는 건너뛴다. [limit] 개를 넘으면 거기서 멈추고 두 번째 값이 true.
(List<LineHit>, int matches, bool truncated) findInText(String text, RegExp re, {int limit = 100000}) {
  final hits = <LineHit>[];
  var line = 0, lineStart = 0, scanned = 0, count = 0;
  int? curLine;
  var curStart = 0;
  final spans = <(int, int)>[];

  void flush() {
    if (curLine == null) return;
    var end = text.indexOf('\n', curStart);
    if (end < 0) end = text.length;
    final length = end - curStart;
    var from = 0;
    if (length > _previewMax) {
      from = (spans.first.$1 - _previewLead).clamp(0, length);
    }
    final to = (from + _previewMax).clamp(0, length);
    hits.add(
      LineHit(
        line: curLine!,
        preview: text.substring(curStart + from, curStart + to),
        previewStart: from,
        spans: [...spans],
      ),
    );
    spans.clear();
    curLine = null;
  }

  for (final m in re.allMatches(text)) {
    if (m.end == m.start) continue;
    // m.start 까지 줄을 센다.
    while (true) {
      final nl = text.indexOf('\n', scanned);
      if (nl < 0 || nl >= m.start) break;
      line++;
      lineStart = nl + 1;
      scanned = nl + 1;
    }
    if (curLine != line) {
      flush();
      curLine = line;
      curStart = lineStart;
    }
    var lineEnd = text.indexOf('\n', m.start);
    if (lineEnd < 0) lineEnd = text.length;
    final start = m.start - lineStart;
    spans.add((start, (m.end < lineEnd ? m.end : lineEnd) - m.start));
    count++;
    if (count >= limit) {
      flush();
      return (hits, count, true);
    }
  }
  flush();
  return (hits, count, false);
}
