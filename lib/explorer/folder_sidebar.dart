// 폴더 사이드바 (FEATURES.md F-09): 왼쪽에 연 폴더의 파일 트리. 머리줄에 폴더 이름 · 다른 폴더 열기 · 다시 읽기 · 닫기,
// 오른쪽 가장자리를 끌어 폭을 바꾼다. 파일은 두 번 누르거나 Enter 로 연다 (file_tree.dart). 지금 문서를 트리에서 강조한다.

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'file_tree.dart';
import 'folder_sidebar_state.dart';

class FolderSidebar extends StatelessWidget {
  const FolderSidebar({
    super.key,
    required this.state,
    required this.onOpenFile,
    required this.onOpenFolder,
    this.activePath,
  });

  final FolderSidebarState state;
  final ValueChanged<String> onOpenFile;

  /// 폴더 고르기 (다른 폴더 열기).
  final VoidCallback onOpenFolder;
  final String? activePath;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final folder = state.folder;
    Widget button(DuotoneIcon icon, String tooltip, VoidCallback onTap, {Key? key}) => IconButton(
      key: key,
      tooltip: tooltip,
      iconSize: 16,
      visualDensity: VisualDensity.compact,
      icon: AppIcon(icon),
      onPressed: onTap,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: state.width,
          child: Material(
            key: const ValueKey('folder-sidebar'),
            color: scheme.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
                  child: Row(
                    children: [
                      Expanded(
                        child: Tooltip(
                          message: folder ?? '',
                          child: Text(
                            folder == null ? l10n.sidebarTitle : _name(folder),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ),
                      button(AppIcons.folderOpen, l10n.sidebarOpenFolder, onOpenFolder),
                      if (folder != null) button(AppIcons.arrowsClockwise, l10n.sidebarRefresh, state.refresh),
                      button(
                        AppIcons.x,
                        l10n.sidebarClose,
                        () => state.setVisible(false),
                        key: const ValueKey('sidebar-close'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: folder == null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l10n.sidebarEmpty,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                OutlinedButton(onPressed: onOpenFolder, child: Text(l10n.sidebarOpenFolder)),
                              ],
                            ),
                          ),
                        )
                      : FileTree(
                          key: ValueKey('tree:$folder'),
                          root: folder,
                          activePath: activePath,
                          revision: state.revision,
                          expandTo: activePath == null ? null : _parentOf(activePath!),
                          onOpenFile: onOpenFile,
                        ),
                ),
              ],
            ),
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          child: GestureDetector(
            key: const ValueKey('sidebar-resize'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => state.setWidth(state.width + d.delta.dx),
            child: Container(width: 4, color: theme.dividerColor.withValues(alpha: 0.4)),
          ),
        ),
      ],
    );
  }

  static String _name(String path) {
    final parts = path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? path : parts.last;
  }

  static String? _parentOf(String path) {
    final i = path.lastIndexOf(RegExp(r'[/\\]'));
    return i <= 0 ? null : path.substring(0, i);
  }
}
