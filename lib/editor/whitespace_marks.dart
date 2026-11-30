// 공백·탭·줄끝 문자 보기 (FEATURES.md V-09). 공백은 가운데 점, 탭은 탭 폭만큼의 화살표, 줄끝은 문서의 줄끝 이름(LF·CRLF·CR)을
// 옅게 그린다. 들여쓰기 안내선(indent_guides.dart)·짝 괄호(bracket_highlight.dart)처럼 줄 번호 칸 끝에서 폭 0 으로 글 위에 그린다.
//
// 포크를 고치지 않는다: 글자 위치는 편집기가 그린 줄(CodeLineRenderParagraph.getOffset)에서 바로 얻는다 — 탭 폭·한글처럼
// 넓은 글자·구문 강조 글꼴이 그대로 맞는다. 이어진 공백은 처음과 끝 위치만 묻고 고르게 나눈다 (고정폭).
// 보이는 줄만, 편집기가 그린 길이(긴 줄은 잘린 곳)까지만 본다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import 'indent_guides.dart';

class WhitespaceMarks extends StatelessWidget {
  const WhitespaceMarks({
    super.key,
    required this.editing,
    required this.indicator,
    required this.horizontal,
    required this.textInset,
    required this.color,
    required this.spaces,
    this.lineEnd,
    this.labelStyle,
  });

  final CodeLineEditingController editing;
  final CodeIndicatorValueNotifier indicator;
  final ScrollController horizontal;

  /// 이 위젯의 왼쪽 가장자리에서 글의 첫 글자까지.
  final double textInset;
  final Color color;

  /// 공백·탭을 그린다.
  final bool spaces;

  /// 줄끝에 적을 이름 (`LF`). null 이면 줄끝을 그리지 않는다.
  final String? lineEnd;

  /// 줄끝 이름의 글꼴 (편집기 글꼴, 배율 포함). 없으면 기본.
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(0, double.infinity), painter: _WhitespacePainter(this));
}

class _WhitespacePainter extends CustomPainter {
  _WhitespacePainter(this.w) : super(repaint: Listenable.merge([w.indicator, w.horizontal]));

  final WhitespaceMarks w;

  TextPainter? _label;

  @override
  void paint(Canvas canvas, Size size) {
    final lineEnd = w.lineEnd;
    if (!w.spaces && lineEnd == null) return;
    final paragraphs = w.indicator.value?.paragraphs;
    if (paragraphs == null || paragraphs.isEmpty) return;
    final lines = w.editing.codeLines;
    final scroll = horizontalOffset(w.horizontal);
    final viewport = w.horizontal.hasClients && w.horizontal.position.hasViewportDimension
        ? w.horizontal.position.viewportDimension
        : double.infinity;
    final dot = Paint()..color = w.color;
    final arrow = Paint()
      ..color = w.color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (final p in paragraphs) {
      if (p.index < 0 || p.index >= lines.length) continue;
      final text = lines[p.index].text;
      final shown = text.length < p.length ? text.length : p.length;
      final mid = p.top + p.preferredLineHeight / 2;
      double? xAt(int offset) {
        final o = p.getOffset(TextPosition(offset: offset));
        return o == null ? null : w.textInset + o.dx - scroll;
      }

      // 줄 바꿈으로 여러 줄이 된 줄: 글자마다 편집기가 그린 줄(row)과 위치를 묻는다.
      if (p.height > p.preferredLineHeight * 1.5) {
        _paintWrapped(canvas, p, text, shown, dot, arrow, lineEnd != null && p.index < lines.length - 1);
        continue;
      }

      if (w.spaces) {
        var i = 0;
        while (i < shown) {
          final c = text.codeUnitAt(i);
          if (c == 0x20) {
            var end = i + 1;
            while (end < shown && text.codeUnitAt(end) == 0x20) {
              end++;
            }
            final x0 = xAt(i), x1 = xAt(end);
            if (x0 != null && x1 != null && x1 > 0 && x0 < viewport) {
              final step = (x1 - x0) / (end - i);
              final r = (step / 9).clamp(0.8, 1.6);
              for (var k = 0; k < end - i; k++) {
                final x = x0 + step * (k + 0.5);
                if (x < 0 || x > viewport) continue;
                canvas.drawCircle(Offset(x, mid), r, dot);
              }
            }
            i = end;
          } else if (c == 0x09) {
            final x0 = xAt(i), x1 = xAt(i + 1);
            if (x0 != null && x1 != null && x1 > 0 && x0 < viewport) _drawTab(canvas, x0, x1, mid, arrow);
            i++;
          } else {
            i++;
          }
        }
      }

      // 마지막 줄 뒤에는 줄끝이 없다.
      if (lineEnd != null && p.index < lines.length - 1 && shown == text.length) {
        final x = xAt(text.length);
        if (x != null && x < viewport) _drawLabel(canvas, lineEnd, x, p.top, p.preferredLineHeight);
      }
    }
  }

  void _paintWrapped(
    Canvas canvas,
    CodeLineRenderParagraph p,
    String text,
    int shown,
    Paint dot,
    Paint arrow,
    bool withLineEnd,
  ) {
    final height = p.preferredLineHeight;
    (double, int)? at(int offset) {
      final o = p.getOffset(TextPosition(offset: offset));
      return o == null ? null : (w.textInset + o.dx, (o.dy / height).round());
    }

    if (w.spaces) {
      var width = height / 4;
      for (var i = 0; i < shown; i++) {
        final c = text.codeUnitAt(i);
        if (c != 0x20 && c != 0x09) continue;
        final a = at(i), b = at(i + 1);
        if (a == null) continue;
        // 줄의 마지막 글자는 다음 위치가 아랫줄이다: 앞에서 잰 폭을 쓴다.
        final sameRow = b != null && b.$2 == a.$2 && b.$1 > a.$1;
        if (sameRow && c == 0x20) width = b.$1 - a.$1;
        final mid = p.top + a.$2 * height + height / 2;
        if (c == 0x20) {
          canvas.drawCircle(Offset(a.$1 + width / 2, mid), (width / 9).clamp(0.8, 1.6), dot);
        } else {
          _drawTab(canvas, a.$1, sameRow ? b.$1 : a.$1 + width * 2, mid, arrow);
        }
      }
    }
    final lineEnd = w.lineEnd;
    if (withLineEnd && lineEnd != null && shown == text.length) {
      final end = at(text.length);
      if (end != null) _drawLabel(canvas, lineEnd, end.$1, p.top + end.$2 * height, height);
    }
  }

  static void _drawTab(Canvas canvas, double x0, double x1, double mid, Paint paint) {
    final left = x0 + 2, right = x1 - 2;
    if (right - left < 3) return;
    final head = (right - left).clamp(3.0, 4.0);
    canvas
      ..drawLine(Offset(left, mid), Offset(right, mid), paint)
      ..drawLine(Offset(right - head, mid - head), Offset(right, mid), paint)
      ..drawLine(Offset(right - head, mid + head), Offset(right, mid), paint);
  }

  void _drawLabel(Canvas canvas, String label, double x, double top, double lineHeight) {
    final base = w.labelStyle ?? const TextStyle(fontSize: 13);
    final painter = _label ??= TextPainter(
      text: TextSpan(
        text: label,
        style: base.copyWith(
          color: w.color,
          fontSize: (base.fontSize ?? 13) * 0.7,
          height: 1,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = x + 3;
    final y = top + (lineHeight - painter.height) / 2;
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(left - 2, y - 1, painter.width + 4, painter.height + 2),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..color = w.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    painter.paint(canvas, Offset(left, y));
  }

  @override
  bool shouldRepaint(_WhitespacePainter old) =>
      old.w.editing != w.editing ||
      old.w.indicator != w.indicator ||
      old.w.spaces != w.spaces ||
      old.w.lineEnd != w.lineEnd ||
      old.w.color != w.color ||
      old.w.textInset != w.textInset ||
      old.w.labelStyle != w.labelStyle;
}
