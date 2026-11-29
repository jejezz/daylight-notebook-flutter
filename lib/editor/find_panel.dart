import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/app_icons.dart';

// daylight-taskbench lib/editor/find_panel.dart 에서 옮겼다 (FEATURES.md Q-01).
// [Taskbench에서 달라진 곳] 선택 영역에서 찾기 단추(포크 0.10.0+5), 단어 단위 단추(포크 0.10.0+4, 단어 글자는 한글 포함 — editor_document.dart findRegExp), 아이콘은 Phosphor Duotone(AppIcon), 닫혀 있을 때 높이 0, "찾는 중" 표시(찾기는 isolate 에서 돈다), 결과 없음은 오류색, 상태 칸 폭.
// 정규식 바꾸기의 $1(Q-03)과 단어 단위(Q-02)는 M2.

/// 편집기 위에 뜨는 찾기·바꾸기 줄 (Ctrl/Cmd+F, 바꾸기는 왼쪽 화살표 단추).
///
/// 찾는 일은 re_editor의 [CodeFindController]가 한다 — 이 위젯은 모양과 단추만 맡는다.
class FindPanel extends StatelessWidget implements PreferredSizeWidget {
  const FindPanel({
    super.key,
    required this.controller,
    required this.readOnly,
  });

  final CodeFindController controller;
  final bool readOnly;

  static const _rowHeight = 40.0;

  /// 찾기 줄 맨 앞의 바꾸기 토글 폭. 바꾸기 줄의 빈 자리도 같은 폭이어야 두 입력칸의 글이 같은 자리에서 시작한다.
  static const _leadWidth = 40.0;

  bool get _replacing => !readOnly && (controller.value?.replaceMode ?? false);

  /// 닫혀 있으면 0: 편집기는 이 높이만큼 위를 비워 두므로, 닫힌 찾기 줄이 빈 띠로 남지 않게 한다.
  @override
  Size get preferredSize => controller.value == null
      ? Size.zero
      : Size.fromHeight(_replacing ? _rowHeight * 2 : _rowHeight);

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    if (value == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final result = value.result;
    final total = result?.matches.length ?? 0;
    final hasPattern = value.option.pattern.isNotEmpty;
    final status = !hasPattern
        ? ''
        : value.searching && result == null
        ? l10n.findSearching
        : total == 0
        ? l10n.findNoResults
        : l10n.findCount((result?.index ?? 0) + 1, total);

    Widget toggle({
      required DuotoneIcon icon,
      required String tooltip,
      required bool on,
      required VoidCallback onTap,
    }) {
      return IconButton(
        tooltip: tooltip,
        isSelected: on,
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        icon: AppIcon(icon),
        onPressed: onTap,
      );
    }

    Widget field(
      TextEditingController c,
      FocusNode node,
      String hint, {
      VoidCallback? onSubmit,
      ValueChanged<String>? onChanged,
    }) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape):
                  controller.close,
              if (onSubmit != null)
                const SingleActivator(LogicalKeyboardKey.enter, shift: true):
                    controller.previousMatch,
            },
            child: TextField(
              controller: c,
              focusNode: node,
              decoration: InputDecoration(hintText: hint, isDense: true),
              onChanged: onChanged,
              onSubmitted: onSubmit == null ? null : (_) => onSubmit(),
            ),
          ),
        ),
      );
    }

    return Material(
      color: scheme.surfaceContainerHigh,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: [
                if (!readOnly)
                  SizedBox(
                    width: _leadWidth,
                    child: toggle(
                      icon: value.replaceMode
                          ? AppIcons.caretDown
                          : AppIcons.caretRight,
                      tooltip: l10n.findToggleReplace,
                      on: false,
                      onTap: controller.toggleMode,
                    ),
                  ),
                field(
                  controller.findInputController,
                  controller.findInputFocusNode,
                  l10n.findHint,
                  onSubmit: controller.nextMatch,
                ),
                SizedBox(
                  width: 88,
                  child: Text(
                    status,
                    key: const ValueKey('find-status'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: hasPattern && total == 0 && !value.searching ? scheme.error : null,
                    ),
                  ),
                ),
                toggle(
                  icon: AppIcons.textAa,
                  tooltip: l10n.findMatchCase,
                  on: value.option.caseSensitive,
                  onTap: controller.toggleCaseSensitive,
                ),
                toggle(
                  icon: AppIcons.textUnderline,
                  tooltip: l10n.folderSearchWholeWord,
                  on: value.option.wholeWord,
                  onTap: controller.toggleWholeWord,
                ),
                toggle(
                  icon: AppIcons.selection,
                  tooltip: l10n.findInSelection,
                  on: value.option.inSelection,
                  onTap: controller.toggleInSelection,
                ),
                toggle(
                  icon: AppIcons.code,
                  tooltip: l10n.findRegex,
                  on: value.option.regex,
                  onTap: controller.toggleRegex,
                ),
                toggle(
                  icon: AppIcons.arrowUp,
                  tooltip: l10n.findPrevious,
                  on: false,
                  onTap: controller.previousMatch,
                ),
                toggle(
                  icon: AppIcons.arrowDown,
                  tooltip: l10n.findNext,
                  on: false,
                  onTap: controller.nextMatch,
                ),
                toggle(
                  icon: AppIcons.x,
                  tooltip: l10n.findClose,
                  on: false,
                  onTap: controller.close,
                ),
              ],
            ),
          ),
          if (_replacing)
            SizedBox(
              height: _rowHeight,
              child: Row(
                children: [
                  const SizedBox(width: _leadWidth),
                  field(
                    controller.replaceInputController,
                    controller.replaceInputFocusNode,
                    l10n.findReplaceHint,
                    onSubmit: controller.replaceMatch,
                  ),
                  TextButton(
                    onPressed: controller.replaceMatch,
                    child: Text(l10n.findReplaceOne),
                  ),
                  TextButton(
                    onPressed: controller.replaceAllMatches,
                    child: Text(l10n.findReplaceAll),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
