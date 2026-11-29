// SVG 보기 (FEATURES.md W-03). SVG 는 글(XML)이라 편집기로 열고, 👁 로 그림 ↔ 원문, 나란히 보면 고치는 대로 그린다.
// 그리지 못하는 SVG(문법 오류, 지원하지 않는 요소)는 이유를 보이고 원문은 그대로 둔다.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../l10n/app_localizations.dart';
import 'zoom_canvas.dart';

class SvgView extends StatelessWidget {
  const SvgView({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ZoomCanvas(
      info: const ['SVG'],
      child: SvgPicture.string(
        text,
        key: ValueKey(text.hashCode),
        placeholderBuilder: (_) => const SizedBox(width: 1, height: 1),
        errorBuilder: (_, error, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.svgUnreadable, key: const ValueKey('svg-error')),
        ),
      ),
    );
  }
}
