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

/// (메뉴 이름, 묶음들). 묶음 사이에 구분선이 들어간다.
List<(String Function(AppLocalizations), List<List<String>>)> get _layout => [
  (
    (l) => l.menuFile,
    [
      [CommandIds.newFile, CommandIds.open, CommandIds.importClipboard, _recentMenu],
      [CommandIds.save, CommandIds.saveAs],
      [CommandIds.closeTab, CommandIds.reopenClosed],
    ],
  ),
  (
    (l) => l.menuEdit,
    [
      [CommandIds.find, CommandIds.replace, CommandIds.goToLine],
      [CommandIds.findInFolder],
    ],
  ),
  (
    (l) => l.menuView,
    [
      [CommandIds.zoomIn, CommandIds.zoomOut, CommandIds.zoomReset],
      [CommandIds.foldAll, CommandIds.unfoldAll, CommandIds.toggleFold],
      [CommandIds.markdownPreview],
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

  return [
    for (final (label, groups) in _layout)
      PlatformMenu(
        label: label(l10n),
        menus: [
          for (final group in groups)
            PlatformMenuItemGroup(members: [for (final id in group) id == _recentMenu ? recent() : item(id)]),
        ],
      ),
  ];
}

/// 메뉴에 보일 경로: 파일 이름 — 폴더 이름.
String _shortPath(String path) {
  final parts = path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty).toList();
  if (parts.length < 2) return path;
  return '${parts.last} — ${parts[parts.length - 2]}';
}
