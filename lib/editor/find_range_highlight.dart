// 찾기의 "선택 영역에서" 범위 칠하기 (FEATURES.md Q-02). 찾기가 보는 범위를 옅게 칠한다 — 범위를 켠 뒤 커서를
// 옮겨도 어디에서 찾는지 보인다. 짝 괄호(bracket_highlight.dart)처럼 줄 번호 칸 끝에서 폭 0 으로 글 위에 그린다.
// 글자 위치는 편집기가 그린 줄(getRangeRects)에서 얻는다 — 한글·탭·줄 바꿈이 그대로 맞는다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import 'folding.dart';
import 'indent_guides.dart';

class FindRangeHighlight extends StatelessWidget {
  const FindRangeHighlight({
    super.key,
    required this.find,
    required this.editing,
    required this.indicator,
    required this.horizontal,
    required this.textInset,
    required this.color,
  });

  final CodeFindController find;
  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;
  final ScrollController horizontal;

  /// 이 위젯의 왼쪽 가장자리에서 글의 첫 글자까지.
  final double textInset;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(0, double.infinity),
    painter: FindRangePainter(this),
  );
}

@visibleForTesting
class FindRangePainter extends CustomPainter {
  FindRangePainter(this.w) : super(repaint: Listenable.merge([w.find, w.indicator, w.horizontal, w.editing]));

  final FindRangeHighlight w;

  /// 지금 보이는 줄에서 칠할 사각형들 (이 위젯의 좌표).
  List<Rect> rects() {
    // 찾기 줄이 닫히면 값이 없다.
    final range = w.find.value?.option.range;
    final paragraphs = w.indicator.value?.paragraphs;
    if (range == null || paragraphs == null) return const [];
    final lines = w.editing.codeLines;
    final start = range.start, end = range.end;
    final scroll = horizontalOffset(w.horizontal);
    final result = <Rect>[];
    for (final p in paragraphs) {
      if (p.index < 0 || p.index >= lines.length) continue;
      // 범위의 줄 번호는 접기와 상관없는 실제 줄 번호다.
      final line = realLineOf(lines, p.index);
      if (line < start.index || line > end.index) continue;
      final length = lines[p.index].text.length;
      final from = line == start.index ? start.offset.clamp(0, length) : 0;
      final to = line == end.index ? end.offset.clamp(0, length) : length;
      final origin = Offset(w.textInset - scroll, p.top);
      if (to > from) {
        result.addAll([for (final r in p.getRangeRects(TextRange(start: from, end: to))) r.shift(origin)]);
      } else if (line > start.index && line < end.index) {
        // 범위 안의 빈 줄도 끊기지 않게.
        result.add(Rect.fromLTWH(origin.dx, origin.dy, 6, p.preferredLineHeight));
      }
    }
    return result;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final found = rects();
    if (found.isEmpty) return;
    final paint = Paint()..color = w.color;
    canvas
      ..save()
      // 옆으로 밀린 범위가 줄 번호 칸을 덮지 않게.
      ..clipRect(Rect.fromLTRB(0, 0, 100000, size.height));
    for (final r in found) {
      canvas.drawRect(r, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FindRangePainter old) =>
      old.w.find != w.find ||
      old.w.editing != w.editing ||
      old.w.indicator != w.indicator ||
      old.w.color != w.color ||
      old.w.textInset != w.textInset;
}
