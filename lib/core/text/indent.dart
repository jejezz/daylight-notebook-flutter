// 들여쓰기: 문서별 판별과 탭↔공백 바꾸기 (FEATURES.md E-05). Flutter 에 의존하지 않는다.

/// 들여쓰기 방식: 탭, 또는 공백 n 칸. 탭이면 [size] 는 탭 한 칸의 너비(바꾸기에 쓴다).
class IndentStyle {
  const IndentStyle.tabs([this.size = 4]) : useTabs = true;
  const IndentStyle.spaces(this.size) : useTabs = false;

  final bool useTabs;
  final int size;

  /// 들여쓰기 한 단계의 글.
  String get unit => useTabs ? '\t' : ' ' * size;

  /// 설정에 남기는 이름: `tab`, `space4`.
  String encode() => useTabs ? 'tab' : 'space$size';

  static IndentStyle? decode(String? s) {
    if (s == 'tab') return const IndentStyle.tabs();
    final n = s != null && s.startsWith('space') ? int.tryParse(s.substring(5)) : null;
    return n != null && n >= 1 && n <= 16 ? IndentStyle.spaces(n) : null;
  }

  @override
  bool operator ==(Object other) => other is IndentStyle && other.useTabs == useTabs && other.size == size;

  @override
  int get hashCode => Object.hash(useTabs, size);

  @override
  String toString() => encode();
}

/// [text] 의 들여쓰기 방식. 들여 쓴 줄이 없으면 null (그때는 설정의 기본값을 쓴다). 앞 2,000 줄만 본다.
///
/// 탭으로 시작하는 줄이 공백으로 시작하는 줄보다 많으면 탭. 공백이면 이웃한 줄 사이 들여쓰기 차이 가운데 가장 흔한 것
/// (1 은 빼고) — 첫 줄들만 보면 정렬 맞춤용 공백에 속는다.
IndentStyle? detectIndentStyle(String text) {
  var tabs = 0, spaces = 0, previous = 0, lines = 0;
  final steps = <int, int>{};
  var start = 0;
  while (start <= text.length && lines < 2000) {
    var end = text.indexOf('\n', start);
    if (end < 0) end = text.length;
    lines++;
    var n = 0;
    while (start + n < end && text.codeUnitAt(start + n) == 0x20) {
      n++;
    }
    final blank = text.substring(start, end).trim().isEmpty;
    if (!blank) {
      if (start < end && text.codeUnitAt(start) == 0x09) {
        tabs++;
      } else {
        if (n > 0) spaces++;
        final step = (n - previous).abs();
        if (step > 1) steps[step] = (steps[step] ?? 0) + 1;
        previous = n;
      }
    }
    start = end + 1;
  }
  if (tabs == 0 && spaces == 0) return null;
  if (tabs > spaces) return const IndentStyle.tabs();
  if (steps.isEmpty) return null;
  final best = steps.entries.reduce((a, b) => b.value > a.value || (b.value == a.value && b.key < a.key) ? b : a);
  return IndentStyle.spaces(best.key);
}

/// [detectIndentStyle] 의 한 단계 글. 들여 쓴 줄이 없으면 [fallback]. 정렬(formatters.dart)이 쓴다.
String detectIndent(String text, {String fallback = '  '}) => detectIndentStyle(text)?.unit ?? fallback;

/// 줄마다 앞의 공백·탭을 [to] 방식으로 다시 쓴다 (줄 가운데의 탭은 그대로). 탭은 [tabSize] 칸마다 서는 자리까지 센다.
/// 바뀐 글과 바뀐 줄 수.
(String, int) reindent(String text, IndentStyle to, {required int tabSize}) {
  final out = StringBuffer();
  var changed = 0;
  var start = 0;
  while (true) {
    var end = text.indexOf('\n', start);
    final last = end < 0;
    if (last) end = text.length;
    var i = start, width = 0;
    for (; i < end; i++) {
      final c = text.codeUnitAt(i);
      if (c == 0x20) {
        width++;
      } else if (c == 0x09) {
        width += tabSize - width % tabSize;
      } else {
        break;
      }
    }
    final lead = text.substring(start, i);
    final next = to.useTabs ? '${'\t' * (width ~/ tabSize)}${' ' * (width % tabSize)}' : ' ' * width;
    if (next != lead) changed++;
    out
      ..write(next)
      ..write(text.substring(i, end));
    if (last) break;
    out.write('\n');
    start = end + 1;
  }
  return (out.toString(), changed);
}
