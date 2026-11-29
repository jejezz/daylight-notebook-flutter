// 그림·SVG 를 확대·이동하며 보는 바탕 (W-02, W-03). 처음엔 칸에 맞춰(작으면 원래 크기) 가운데에 두고,
// 휠·트랙패드로 확대, 끌어서 이동, 두 번 누르면 "칸에 맞춤 ↔ 실제 크기". 투명한 곳은 바둑판으로 보인다.
// 오른쪽 아래에 정보(종류·크기·배율)를 적는다.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ZoomCanvas extends StatefulWidget {
  const ZoomCanvas({super.key, required this.child, this.naturalSize, this.info = const []});

  /// 그릴 것. 원래 크기로 그려지는 위젯 (Image, SvgPicture).
  final Widget child;

  /// 원래 크기. 알면 "실제 크기"와 배율 표시에 쓴다.
  final Size? naturalSize;

  /// 정보 줄에 적을 것들 (`PNG`, `640 × 480`, `12 KB`). 배율은 덧붙인다.
  final List<String> info;

  static const minScale = 0.05;
  static const maxScale = 32.0;

  @override
  State<ZoomCanvas> createState() => _ZoomCanvasState();
}

class _ZoomCanvasState extends State<ZoomCanvas> {
  final _transform = TransformationController();
  Size _viewport = Size.zero;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// 칸에 맞춰 그린 배율 (작은 그림은 1).
  double get _fitScale {
    final s = widget.naturalSize;
    if (s == null || s.isEmpty || _viewport.isEmpty) return 1;
    final fit = [_viewport.width / s.width, _viewport.height / s.height].reduce((a, b) => a < b ? a : b);
    return fit < 1 ? fit : 1;
  }

  /// 원래 크기 대비 지금 배율 (%).
  int get _percent => (_fitScale * _transform.value.getMaxScaleOnAxis() * 100).round();

  void _toggleActualSize(TapDownDetails? at) {
    final zoomed = _transform.value.getMaxScaleOnAxis();
    if ((zoomed - 1).abs() > 0.01 || _fitScale >= 1) {
      _transform.value = Matrix4.identity();
      return;
    }
    // 누른 곳을 가운데 두고 실제 크기로.
    final k = 1 / _fitScale;
    final focus = at?.localPosition ?? _viewport.center(Offset.zero);
    _transform.value = Matrix4.identity()
      ..translateByDouble(focus.dx - focus.dx * k, focus.dy - focus.dy * k, 0, 1)
      ..scaleByDouble(k, k, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    TapDownDetails? lastTap;
    return ColoredBox(
      color: scheme.surfaceContainerLowest,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _viewport = constraints.biggest;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onDoubleTapDown: (d) => lastTap = d,
                  onDoubleTap: () => _toggleActualSize(lastTap),
                  child: InteractiveViewer(
                    key: const ValueKey('zoom-canvas'),
                    transformationController: _transform,
                    minScale: ZoomCanvas.minScale,
                    maxScale: ZoomCanvas.maxScale,
                    boundaryMargin: const EdgeInsets.all(double.infinity),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: CustomPaint(
                          painter: _Checkerboard(scheme.surfaceContainerHigh, scheme.surfaceContainerLow),
                          child: widget.child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                      child: Text(
                        [...widget.info, '$_percent%'].join('  ·  '),
                        key: const ValueKey('zoom-info'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 투명한 곳을 알아보게 하는 바둑판.
class _Checkerboard extends CustomPainter {
  _Checkerboard(this.a, this.b);

  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    // 큰 그림에서 칸이 수십만 개가 되지 않게, 긴 변에 64칸 이하.
    final longest = size.width > size.height ? size.width : size.height;
    final cell = longest / 64 > 8 ? longest / 64 : 8.0;
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final dark = Paint()..color = b;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = ((y / cell).round().isOdd ? cell : 0.0); x < size.width; x += cell * 2) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), dark);
      }
    }
  }

  @override
  bool shouldRepaint(_Checkerboard old) => old.a != a || old.b != b;
}
