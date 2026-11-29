// 줄 번호 칸 왼쪽 여백의 북마크 점 (FEATURES.md S-06). 누르면 그 줄의 북마크를 켜고 끈다.
// 편집기가 그린 줄 목록(CodeIndicatorValueNotifier)을 따라 그리므로 접기·스크롤·확대를 따라간다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import 'editor_document.dart';
import 'folding.dart';

class BookmarkMargin extends StatelessWidget {
  const BookmarkMargin({
    super.key,
    required this.width,
    required this.document,
    required this.indicator,
    required this.color,
  });

  final double width;
  final EditorDocument document;
  final CodeIndicatorValueNotifier indicator;
  final Color color;

  int _realLine(int displayIndex) => realLineOf(document.controller.codeLines, displayIndex);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: GestureDetector(
      key: const ValueKey('bookmark-margin'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        for (final p in indicator.value?.paragraphs ?? const <CodeLineRenderParagraph>[]) {
          if (details.localPosition.dy >= p.top && details.localPosition.dy < p.bottom) {
            document.toggleBookmark(_realLine(p.index));
            return;
          }
        }
      },
      // 편집기는 그리는 도중에 줄 목록을 알린다: 다시 만들지 않고 다시 칠하기만 한다 (줄 번호 칸과 같다).
      child: CustomPaint(size: Size.infinite, painter: _DotsPainter(document, indicator, color, _realLine)),
    ),
  );
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.document, this.indicator, this.color, this.realLine)
    : super(repaint: Listenable.merge([indicator, document.bookmarkChanges]));

  final EditorDocument document;
  final CodeIndicatorValueNotifier indicator;
  final Color color;
  final int Function(int displayIndex) realLine;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final p in indicator.value?.paragraphs ?? const <CodeLineRenderParagraph>[]) {
      if (!document.isBookmarked(realLine(p.index))) continue;
      final height = p.preferredLineHeight;
      final r = (height * 0.18).clamp(2.5, 6.0);
      canvas.drawCircle(Offset(size.width / 2 + 1, p.top + height / 2), r, paint);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color || old.document != document || old.indicator != indicator;
}
