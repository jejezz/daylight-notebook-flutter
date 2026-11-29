// 앱 안 UI 아이콘: Phosphor Duotone (conventions/icons.md "앱 안 UI 아이콘 테마" 권고).
//
// 규약은 `phosphor_flutter` 패키지를 권하지만 2.1.0 은 Flutter 3.47 에서 컴파일되지 않는다 (`IconData` 를 상속하는데
// `IconData` 가 final class 가 됐다 — daylight-commander UI_UX.md 에도 같은 기록). 그래서 그 패키지의 Duotone 글꼴
// (MIT, assets/fonts/phosphor_duotone.ttf)을 앱에 두고, 쓰는 아이콘만 const IconData 로 만든다 (tool/icons/gen_phosphor.py).
// release 빌드는 쓰는 글리프만 남긴다(아이콘 글꼴 줄이기).
//
// 모든 UI 아이콘은 [AppIcon] 하나로 그린다. 한 앱에 Duotone 하나만 쓴다: 선택 상태는 아이콘을 바꾸지 말고 색으로.

import 'package:flutter/widgets.dart';

part 'phosphor_duotone.g.dart';

const _family = 'PhosphorDuotone';

/// Duotone 아이콘 하나: 윤곽([primary])과 그 아래 옅게 칠하는 면([secondary]).
class DuotoneIcon {
  const DuotoneIcon(this.primary, this.secondary);

  final IconData primary;
  final IconData secondary;
}

/// Duotone 아이콘을 그린다. 크기·색은 [Icon] 처럼 주변 IconTheme 을 따른다 (IconButton 안에서는 단추 색).
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color, this.semanticLabel});

  final DuotoneIcon icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  /// 면의 짙기 (phosphor_flutter 와 같은 값).
  static const secondaryOpacity = 0.2;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final c = color ?? theme.color ?? const Color(0xFF000000);
    return Stack(
      alignment: Alignment.center,
      children: [
        // Opacity 위젯 대신 색에 짙기를 곱한다: 레이어를 따로 만들지 않는다.
        Icon(icon.secondary, size: size, color: c.withValues(alpha: c.a * secondaryOpacity)),
        Icon(icon.primary, size: size, color: c, semanticLabel: semanticLabel),
      ],
    );
  }
}
