// 문서의 들여쓰기 판별 (FEATURES.md E-05 의 첫 부분). 정렬(formatters.dart)이 문서와 같은 들여쓰기를 쓰게 한다.

/// [text] 가 쓰는 들여쓰기 한 단계: 탭, 또는 공백 n 개. 들여 쓴 줄이 없으면 [fallback].
///
/// 탭으로 시작하는 줄이 공백으로 시작하는 줄보다 많으면 탭. 공백이면 이웃한 줄 사이 들여쓰기 차이 가운데 가장 흔한 것
/// (2·4·8 등, 1 은 빼고) — 첫 줄들만 보면 정렬 맞춤용 공백에 속는다.
String detectIndent(String text, {String fallback = '  '}) {
  var tabs = 0, spaces = 0;
  final steps = <int, int>{};
  var previous = 0;
  var scanned = 0;
  for (final line in text.split('\n')) {
    if (++scanned > 2000) break;
    if (line.trim().isEmpty) continue;
    if (line.startsWith('\t')) {
      tabs++;
      continue;
    }
    var n = 0;
    while (n < line.length && line.codeUnitAt(n) == 0x20) {
      n++;
    }
    if (n > 0) spaces++;
    final step = (n - previous).abs();
    if (step > 1) steps[step] = (steps[step] ?? 0) + 1;
    previous = n;
  }
  if (tabs > spaces) return '\t';
  if (steps.isEmpty) return fallback;
  final best = steps.entries.reduce((a, b) => b.value > a.value || (b.value == a.value && b.key < a.key) ? b : a);
  return ' ' * best.key;
}
