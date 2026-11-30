// 탭 줄 아래의 도구 줄: 왼쪽에 언어(또는 보기 종류), 오른쪽에 글자 배율·모두 접기·모두 펴기·정렬·미리 보기·저장·다른 이름으로 저장.
// 구성은 daylight-taskbench lib/editor/editor_pane.dart 의 `_Toolbar` 를 옮겼다.
// 달라진 곳: 아이콘은 AppIcon, 나란히 미리 보기 단추, 보기만 하는 문서(그림·Hex·비교·초대형)의 이름과 단추,
// 큰 파일에서는 접기 단추를 숨긴다, 분할 화면에서는 영역마다 하나다.

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../viewers/viewer.dart';
import 'editor_commands.dart';
import 'editor_document.dart';
import 'editor_settings.dart';
import 'status_bar.dart';

class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.document,
    required this.tooltip,
    required this.onFoldAll,
    required this.onUnfoldAll,
    required this.onFormat,
    required this.onPreview,
    required this.onSplitPreview,
    required this.onSave,
    required this.onSaveAs,
  });

  static const height = 40.0;

  final EditorDocument document;

  /// 명령 id 의 이름과 단축키 (명령 등록부).
  final String Function(String commandId) tooltip;

  final VoidCallback onFoldAll;
  final VoidCallback onUnfoldAll;
  final VoidCallback onFormat;
  final VoidCallback onPreview;
  final VoidCallback onSplitPreview;
  final VoidCallback onSave;
  final VoidCallback onSaveAs;

  /// 왼쪽에 보일 이름: 강조 언어, 보기만 하는 문서는 그 종류.
  static String labelOf(EditorDocument doc, AppLocalizations l10n) {
    if (doc.image case final image?) return image.label;
    if (doc.hex) return 'Hex';
    if (doc.compare != null) return l10n.toolbarCompare;
    return doc.language.isPlain ? l10n.languagePlain : doc.language.label;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = EditorSettingsScope.maybeOf(context);
    final doc = document;
    // 편집기가 보이는지 (미리 보기만 보이는 중이 아닌지).
    final editing = !doc.viewOnly && doc.viewMode != ViewMode.view;
    final canFold = editing && StatusBar.highlightOn(doc);
    final canFormat =
        editing && doc.readOnly == null && (doc.language.id == 'json' || doc.language.id == 'xml');
    final canPreview = !doc.viewOnly && doc.hasViewer;

    Widget iconButton(String key, Widget icon, String tip, VoidCallback? onPressed, {bool? selected}) => IconButton(
      key: ValueKey(key),
      tooltip: tip,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      isSelected: selected,
      icon: icon,
      onPressed: onPressed,
    );
    Widget button(String key, DuotoneIcon icon, String tip, VoidCallback? onPressed, {bool? selected}) =>
        iconButton(key, AppIcon(icon), tip, onPressed, selected: selected);

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          // 좁은 분할 화면에서도 넘치지 않게 가로로 민다.
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.sm),
              child: Row(
                // 이름과 단추를 양 끝으로 벌린다 (Spacer 는 가로 스크롤 안에서 쓸 수 없다).
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    labelOf(doc, l10n),
                    key: const ValueKey('toolbar-language'),
                    style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 글자 배율 (V-04): 누르면 100% 로. 그림은 뷰어가 따로 확대한다.
                      if (settings != null && doc.image == null)
                        Tooltip(
                          message: l10n.statusZoomReset,
                          child: TextButton(
                            key: const ValueKey('toolbar-zoom'),
                            onPressed: settings.zoomPercent == 100 ? null : settings.resetZoom,
                            child: Text('${settings.zoomPercent}%'),
                          ),
                        ),
                      if (canFold) ...[
                        button('fold-all', AppIcons.arrowsInLineVertical, tooltip(CommandIds.foldAll), onFoldAll),
                        button('unfold-all', AppIcons.arrowsOutLineVertical, tooltip(CommandIds.unfoldAll), onUnfoldAll),
                      ],
                      if (canFormat)
                        button('format-button', AppIcons.textAa, tooltip(CommandIds.formatDocument), onFormat),
                      if (canPreview) ...[
                        // 보는 중이면 "편집"으로, 편집 중이면 미리 보기로 가는 단추.
                        button(
                          'preview-toggle',
                          doc.preview ? AppIcons.pencilSimple : AppIcons.eye,
                          doc.preview ? l10n.actionEditSource : tooltip(CommandIds.markdownPreview),
                          onPreview,
                        ),
                        button(
                          'split-preview-toggle',
                          AppIcons.columns,
                          tooltip(CommandIds.splitPreview),
                          onSplitPreview,
                          selected: doc.viewMode == ViewMode.split,
                        ),
                      ],
                      if (!doc.viewOnly) ...[
                        button('save-button', AppIcons.floppyDisk, tooltip(CommandIds.save), doc.dirty ? onSave : null),
                        // 고치지 않은 문서도 다른 이름으로 남길 수 있다: 늘 켜 둔다.
                        iconButton('save-as-button', const _SaveAsIcon(), tooltip(CommandIds.saveAs), onSaveAs),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "다른 이름으로 저장": 디스켓에 작은 연필을 겹친 그림 (아이콘 글꼴에 알아볼 만한 한 글자가 없다).
class _SaveAsIcon extends StatelessWidget {
  const _SaveAsIcon();

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      const AppIcon(AppIcons.floppyDisk),
      Positioned(
        right: -4,
        bottom: -3,
        child: DecoratedBox(
          // 디스켓의 선과 섞이지 않게 바탕색으로 받친다.
          decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, shape: BoxShape.circle),
          child: const AppIcon(AppIcons.pencilSimple, size: 12),
        ),
      ),
    ],
  );
}
