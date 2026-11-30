// 짝 괄호 칠하기 (FEATURES.md S-07). 커서 옆 괄호와 그 짝에 옅은 상자를 그린다. 들여쓰기 안내선(indent_guides.dart)처럼
// 줄 번호 칸 끝에서 폭 0 으로 글 위에 그리고, 편집기가 그린 줄 목록·가로 스크롤·커서를 따라 다시 칠한다.
// 글자 위치는 줄 앞부분을 편집기 글꼴로 재서 얻는다 — 한글처럼 넓은 글자가 섞여도 맞는다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import '../core/text/brackets.dart';
import '../core/text/code_mask.dart';
import 'indent_guides.dart';

class BracketHighlight extends StatelessWidget {
  const BracketHighlight({
    super.key,
    required this.editing,
    required this.indicator,
    required this.horizontal,
    required this.textStyle,
    required this.textInset,
    required this.color,
    this.marks,
  });

  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;
  final ScrollController horizontal;

  /// 편집기 본문 글꼴 (배율 포함).
  final TextStyle textStyle;

  /// 이 위젯의 왼쪽 가장자리에서 글의 첫 글자까지.
  final double textInset;
  final Color color;

  /// 문서 언어의 문자열·주석 표시: 그 안의 괄호를 세지 않는다.
  final SyntaxMarks? marks;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(0, double.infinity),
    painter: _BracketPainter(editing, indicator, horizontal, textStyle, textInset, color, marks),
  );
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.editing, this.indicator, this.horizontal, this.textStyle, this.textInset, this.color, this.marks)
    : super(repaint: Listenable.merge([indicator, horizontal, editing]));

  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;
  final ScrollController horizontal;
  final TextStyle textStyle;
  final double textInset;
  final Color color;
  final SyntaxMarks? marks;

  // 같은 글·같은 커서면 다시 찾지 않는다 (스크롤만 할 때).
  CodeLines? _forLines;
  CodeLineSelection? _forSelection;
  BracketPair? _pair;

  @override
  void paint(Canvas canvas, Size size) {
    final s = editing.selection;
    final lines = editing.codeLines;
    if (!identical(lines, _forLines) || s != _forSelection) {
      _forLines = lines;
      _forSelection = s;
      _pair = s.isCollapsed
          ? matchBracket(lines.length, (i) => lines[i].text, s.extentIndex, s.extentOffset, marks: marks)
          : null;
    }
    final pair = _pair;
    final paragraphs = indicator.value?.paragraphs;
    if (pair == null || paragraphs == null) return;
    final scroll = horizontalOffset(horizontal);
    final fill = Paint()..color = color.withValues(alpha: 0.22);
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (line, column) in [(pair.openLine, pair.openColumn), (pair.closeLine, pair.closeColumn)]) {
      for (final p in paragraphs) {
        if (p.index != line) continue;
        final text = lines[line].text;
        var left = _width(text.substring(0, column));
        var top = p.top;
        // 줄 바꿈으로 여러 줄이 된 줄은 편집기가 그린 위치를 묻는다.
        if (p.height > p.preferredLineHeight * 1.5) {
          final at = p.getOffset(TextPosition(offset: column));
          if (at == null) continue;
          left = at.dx;
          top += (at.dy / p.preferredLineHeight).round() * p.preferredLineHeight;
        }
        final width = _width(text.substring(column, column + 1));
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(textInset + left - scroll - 0.5, top + 1, width + 1, p.preferredLineHeight - 2),
          const Radius.circular(2),
        );
        if (rect.right < 0) continue; // 옆으로 밀려 보이지 않는 곳
        canvas
          ..drawRRect(rect, fill)
          ..drawRRect(rect, stroke);
      }
    }
  }

  double _width(String s) {
    if (s.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(text: s, style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  @override
  bool shouldRepaint(_BracketPainter old) =>
      old.editing != editing ||
      old.indicator != indicator ||
      old.textStyle != textStyle ||
      old.textInset != textInset ||
      old.color != color ||
      old.marks != marks;
}
