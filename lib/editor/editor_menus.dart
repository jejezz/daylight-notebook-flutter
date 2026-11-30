// macOS 메뉴 막대의 파일·편집·보기 메뉴 (FEATURES.md O-07). 항목은 명령 등록부(editor_commands.dart)에서 id 로 고른다:
// 이름·단축키·흐림은 명령이 정한다. 여기서는 어느 메뉴의 어느 묶음에 놓을지만 정한다.
//
// 편집 화면이 지금 명령 목록과 최근 파일을 [EditorMenuHub] 에 올리면 메뉴 막대(AppMenuBar, 앱 맨 위)가 다시 만든다.
// 메뉴에 단축키를 적으면 macOS 가 그 키를 먼저 받아 메뉴 동작을 부른다 — 화면의 단축키와 같은 명령이라 두 번 일어나지 않는다.

import 'package:flutter/widgets.dart';

import '../commands/command.dart';
import '../l10n/app_localizations.dart';
import 'editor_commands.dart';

class EditorMenuState {
  const EditorMenuState({required this.commands, this.recent = const [], required this.openRecent});

  final CommandRegistry commands;
  final List<String> recent;
  final void Function(String path) openRecent;
}

/// 편집 화면이 지금 상태를 올리는 곳.
class EditorMenuHub extends ValueNotifier<EditorMenuState?> {
  EditorMenuHub() : super(null);
}

/// 최근 파일 하위 메뉴가 들어갈 자리.
const _recentMenu = '#recent';

/// 하위 메뉴: 이름과 그 안의 묶음들.
class _Sub {
  const _Sub(this.label, this.groups);

  final String Function(AppLocalizations) label;
  final List<List<String>> groups;
}

/// (메뉴 이름, 묶음들). 묶음의 항목은 명령 id, [_recentMenu], 또는 [_Sub]. 묶음 사이에 구분선이 들어간다.
List<(String Function(AppLocalizations), List<List<Object>>)> get _layout => [
  (
    (l) => l.menuFile,
    [
      [CommandIds.newFile, CommandIds.open, CommandIds.importClipboard, _recentMenu],
      [CommandIds.quickOpen, CommandIds.openFolder],
      [CommandIds.revealInFolder, CommandIds.copyPath, CommandIds.openTerminal],
      [CommandIds.save, CommandIds.saveAs, CommandIds.saveAll, CommandIds.toggleReadOnly],
      [CommandIds.closeTab, CommandIds.closeOtherTabs, CommandIds.reopenClosed],
    ],
  ),
  (
    (l) => l.menuEdit,
    [
      [CommandIds.find, CommandIds.replace, CommandIds.goToLine, CommandIds.goToMatchingBracket],
      [
        _Sub((l) => l.menuBlockSelection, [
          [CommandIds.blockUp, CommandIds.blockDown, CommandIds.blockLeft, CommandIds.blockRight],
        ]),
      ],
      [CommandIds.findInFolder],
      [
        _Sub((l) => l.menuLines, [
          [CommandIds.sortLines, CommandIds.sortLinesDescending, CommandIds.sortLinesIgnoreCase],
          [CommandIds.removeDuplicateLines, CommandIds.removeEmptyLines, CommandIds.trimTrailing],
          [CommandIds.joinLines, CommandIds.duplicateLines],
        ]),
        _Sub((l) => l.menuCase, [
          [CommandIds.upperCase, CommandIds.lowerCase, CommandIds.titleCase],
          [
            CommandIds.camelCase,
            CommandIds.pascalCase,
            CommandIds.snakeCase,
            CommandIds.kebabCase,
            CommandIds.constantCase,
          ],
        ]),
      ],
      [CommandIds.toggleComment, CommandIds.toggleBlockComment],
      [
        CommandIds.formatDocument,
        CommandIds.compactJson,
        _Sub((l) => l.menuConvert, [
          [CommandIds.base64Encode, CommandIds.base64Decode, CommandIds.urlEncode, CommandIds.urlDecode],
          [CommandIds.timestampToDate, CommandIds.dateToTimestamp],
          [CommandIds.hashes],
        ]),
      ],
      [
        _Sub((l) => l.menuBookmarks, [
          [CommandIds.toggleBookmark, CommandIds.nextBookmark, CommandIds.previousBookmark],
          [CommandIds.copyBookmarkedLines, CommandIds.deleteBookmarkedLines, CommandIds.clearBookmarks],
        ]),
      ],
    ],
  ),
  (
    (l) => l.menuView,
    [
      [CommandIds.zoomIn, CommandIds.zoomOut, CommandIds.zoomReset],
      [CommandIds.foldAll, CommandIds.unfoldAll, CommandIds.toggleFold],
      [CommandIds.toggleWordWrap, CommandIds.showWhitespace, CommandIds.showLineEnds],
      [CommandIds.markdownPreview, CommandIds.splitPreview],
      [CommandIds.openAsHex, CommandIds.openAsText],
      [CommandIds.compare],
      [
        _Sub((l) => l.menuSplit, [
          [CommandIds.moveToOtherPane, CommandIds.focusOtherPane],
          [CommandIds.toggleSplitAxis, CommandIds.unsplit],
        ]),
      ],
      [CommandIds.commandPalette, CommandIds.shortcutList, CommandIds.toggleSidebar],
    ],
  ),
];

/// 메뉴 막대의 앱 메뉴와 Window 메뉴 사이에 넣을 메뉴들.
List<PlatformMenu> buildEditorMenus(AppLocalizations l10n, EditorMenuState state) {
  PlatformMenuItem item(String id) {
    final c = state.commands[id];
    final key = c.primaryKey(mac: true);
    return PlatformMenuItem(
      label: c.label(l10n),
      onSelected: c.enabled ? c.run : null,
      shortcut: c.enabled && key != null ? key.activator(mac: true) : null,
    );
  }

  PlatformMenuItem recent() => PlatformMenu(
    label: l10n.recentTitle,
    menus: [
      for (final path in state.recent.take(10))
        PlatformMenuItem(label: _shortPath(path), onSelected: () => state.openRecent(path)),
      if (state.recent.isEmpty) PlatformMenuItem(label: l10n.menuRecentEmpty),
    ],
  );

  List<PlatformMenuItem> groupsOf(List<List<Object>> groups) => [
    for (final group in groups)
      PlatformMenuItemGroup(
        members: [
          for (final entry in group)
            switch (entry) {
              _recentMenu => recent(),
              final String id => item(id),
              final _Sub sub => PlatformMenu(label: sub.label(l10n), menus: groupsOf(sub.groups)),
              _ => throw ArgumentError.value(entry),
            },
        ],
      ),
  ];

  return [for (final (label, groups) in _layout) PlatformMenu(label: label(l10n), menus: groupsOf(groups))];
}

/// 메뉴에 보일 경로: 파일 이름 — 폴더 이름.
String _shortPath(String path) {
  final parts = path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).toList();
  if (parts.length < 2) return path;
  return '${parts.last} — ${parts[parts.length - 2]}';
}
