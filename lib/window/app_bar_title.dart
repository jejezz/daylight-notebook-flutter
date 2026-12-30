import 'package:flutter/material.dart';

import '../app_identity.dart';
import '../theme/app_theme.dart';
import 'title_bar_style.dart';

/// 앱 바 왼쪽: 앱 아이콘, 앱 이름, 보고 있는 파일 이름 (conventions/title-bar.md §3).
/// 파일 이름은 제목 표시줄의 제목을 숨기는 OS에서만 보인다. 그 자리가 좁으면 앱 이름을 접는다.
class AppBarTitle extends StatelessWidget {
  const AppBarTitle({super.key, this.file, this.path, this.dirty = false, this.showFile});

  final String? file;

  /// 툴팁에 보일 전체 경로.
  final String? path;
  final bool dirty;

  /// 시험용. 주지 않으면 [titleBarHidesTitle]을 따른다.
  final bool? showFile;

  static const _icon = 32.0, _iconGap = 10.0, _nameGap = 14.0;

  /// 파일 이름에 남겨 둘 너비.
  static const _fileWidth = 120.0;

  @override
  Widget build(BuildContext context) {
    final file = (showFile ?? titleBarHidesTitle) ? this.file : null;
    return LayoutBuilder(
      builder: (context, box) {
        final style = DefaultTextStyle.of(context).style;
        final painter = TextPainter(
          text: TextSpan(text: AppIdentity.displayName, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final name = painter.width;
        painter.dispose();
        final showName = file == null || box.maxWidth >= _icon + _iconGap + name + _nameGap + _fileWidth;
        return Row(
          children: [
            Image.asset(
              AppIdentity.iconAsset,
              width: _icon,
              height: _icon,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: _iconGap),
            if (showName)
              file == null
                  ? const Flexible(child: Text(AppIdentity.displayName, overflow: TextOverflow.ellipsis))
                  : const Text(AppIdentity.displayName),
            if (showName && file != null) const SizedBox(width: _nameGap),
            if (file != null)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: path ?? file,
                    child: Text(
                      dirty ? '● $file' : file,
                      key: const ValueKey('app-bar-file'),
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.userContent.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
