// 들여쓰기 안내선 (FEATURES.md V-08): 들여쓴 줄마다 깊이별로 색이 다른 긴 세로선을 글 위에 그려, 어느 블록에 속한
// 줄인지·접으면 어디까지 접히는지 보이게 한다.
// daylight-taskbench lib/editor/indent_guides.dart·indent_levels.dart 를 옮겼다. 달라진 곳:
// - 깊이별 색은 지금 편집기 색 테마의 강조 색(keyword, title, string, number, attr)에서 고른다.
// - 한 단계 폭 감지와 줄 읽기를 조각(segment) 단위로 한다: codeLines[i] 는 조각을 처음부터 찾아 큰 문서에서 느리다.
//
// 줄 번호 옆 표시 줄의 맨 끝에 폭 0으로 놓고, 줄 위치는 편집기가 알려 주는 보이는 줄들의 위치(접힌 구간 포함)를 쓴다.
// 선은 이 위젯 오른쪽, 곧 글이 시작하는 곳부터 그린다. [charWidth] 는 빈칸 하나의 폭이다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

/// 줄 앞의 공백 칸 수 (탭은 [tabWidth]칸). 줄이 비었거나 공백뿐이면 null.
int? leadingColumns(String line, {int tabWidth = 4}) {
  var columns = 0;
  for (var i = 0; i < line.length; i++) {
    final ch = line.codeUnitAt(i);
    if (ch == 0x20) {
      columns++;
    } else if (ch == 0x09) {
      columns += tabWidth;
    } else {
      return columns;
    }
  }
  return null;
}

/// 한 단계가 몇 칸인지: 앞 [limit]줄에서 들여쓰기가 늘어나는 폭 중 가장 작은 값. 알 수 없으면 [fallback].
int detectIndentUnit(Iterable<String> lines, {int limit = 400, int fallback = 2}) {
  var previous = 0;
  int? unit;
  var seen = 0;
  for (final line in lines) {
    if (seen++ >= limit) break;
    final cols = leadingColumns(line);
    if (cols == null) continue;
    final step = cols - previous;
    if (step > 0 && (unit == null || step < unit)) unit = step;
    previous = cols;
  }
  return unit == null || unit < 1 ? fallback : unit.clamp(1, 8);
}

/// [index]번 줄의 들여쓰기 깊이. 빈 줄은 위아래 가장 가까운 글자 있는 줄 중 더 얕은 쪽을 따른다
/// (함수 몸통 안의 빈 줄에서 선이 끊기지 않고, 블록 사이의 빈 줄에서는 이어지지 않는다).
int indentLevelAt(int count, String Function(int) line, int index, int unit, {int scan = 200}) {
  final own = leadingColumns(line(index));
  if (own != null) return own ~/ unit;
  int? up, down;
  for (var i = index - 1; i >= 0 && i >= index - scan; i--) {
    final c = leadingColumns(line(i));
    if (c != null) {
      up = c ~/ unit;
      break;
    }
  }
  for (var i = index + 1; i < count && i <= index + scan; i++) {
    final c = leadingColumns(line(i));
    if (c != null) {
      down = c ~/ unit;
      break;
    }
  }
  if (up == null || down == null) return 0;
  return up < down ? up : down;
}

/// 앞쪽 줄들 (조각 단위로 돈다).
Iterable<String> _firstLines(CodeLines lines) sync* {
  for (final segment in lines.segments) {
    for (final line in segment) {
      yield line.text;
    }
  }
}

class IndentGuides extends StatelessWidget {
  const IndentGuides({
    super.key,
    required this.editing,
    required this.indicator,
    required this.horizontal,
    required this.charWidth,
    required this.textInset,
    required this.colors,
  });

  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;

  /// 가로 스크롤 — 글이 옆으로 밀리면 선도 같이 밀린다.
  final ScrollController horizontal;

  /// 글자 하나의 폭.
  final double charWidth;

  /// 이 위젯의 왼쪽 가장자리에서 글의 첫 글자까지의 거리.
  final double textInset;

  /// 깊이별 색 (돌려 쓴다).
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(0, double.infinity),
    painter: _GuidePainter(
      editing: editing,
      indicator: indicator,
      horizontal: horizontal,
      charWidth: charWidth,
      textInset: textInset,
      colors: colors,
    ),
  );
}

class _GuidePainter extends CustomPainter {
  _GuidePainter({
    required this.editing,
    required this.indicator,
    required this.horizontal,
    required this.charWidth,
    required this.textInset,
    required this.colors,
  }) : super(repaint: Listenable.merge([indicator, horizontal, editing]));

  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;
  final ScrollController horizontal;
  final double charWidth;
  final double textInset;
  final List<Color> colors;

  CodeLines? _unitFor;
  int _unit = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final value = indicator.value;
    if (value == null || value.paragraphs.isEmpty) return;
    final codeLines = editing.codeLines;
    if (!identical(_unitFor, codeLines)) {
      _unitFor = codeLines;
      _unit = detectIndentUnit(_firstLines(codeLines));
    }
    final scroll = horizontalOffset(horizontal);
    final step = _unit * charWidth;
    final paint = Paint()..strokeWidth = 1.2;
    final count = codeLines.length;
    for (final p in value.paragraphs) {
      if (p.index >= count) continue;
      final level = indentLevelAt(count, (i) => codeLines[i].text, p.index, _unit);
      // 줄 바꿈으로 여러 줄이 된 줄은 첫 줄에만 긋는다: 이어진 줄은 맨 왼쪽부터 글이 있다.
      final height = p.height > p.preferredLineHeight * 1.5 ? p.preferredLineHeight : p.height;
      for (var k = 0; k < level; k++) {
        final x = textInset + k * step - scroll + 0.5;
        if (x < -1) continue; // 옆으로 밀려 글 영역 왼쪽으로 나간 선
        canvas.drawLine(
          Offset(x, p.top),
          Offset(x, p.top + height),
          paint..color = colors[k % colors.length].withValues(alpha: 0.38),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) =>
      old.charWidth != charWidth ||
      old.textInset != textInset ||
      old.editing != editing ||
      old.indicator != indicator ||
      old.colors != colors;
}

/// 가로 스크롤 위치. 편집기를 고칠 수 있게↔읽기 전용으로 바꾸는 순간 한 프레임 동안 스크롤 보기가 둘 붙어 있어
/// [ScrollController.offset] 이 assert 로 멈춘다 — 그때는 마지막에 붙은 것을 쓴다.
double horizontalOffset(ScrollController c) {
  final positions = c.positions;
  if (positions.isEmpty) return 0;
  return positions.last.pixels;
}
