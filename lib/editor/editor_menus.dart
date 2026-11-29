// macOS 메뉴 막대의 파일·편집·보기 메뉴 (FEATURES.md O-07).
//
// 동작은 편집 화면(WorkspaceScreen)이 들고 있고, 메뉴 막대는 앱 맨 위(AppMenuBar)에 있다. 화면이 지금 할 수 있는 동작을
// [EditorMenuHub] 에 올리면 메뉴 막대가 그것으로 메뉴를 만든다. 문서가 없으면 문서 동작은 흐리게 보인다.
// 메뉴에 단축키를 적으면 macOS 가 그 키를 먼저 받아 메뉴 동작을 부른다 — 화면의 단축키와 같은 동작이라 두 번 일어나지 않는다.
// 복사·붙여넣기·실행 취소는 편집기가 직접 받으므로 메뉴에 넣지 않는다.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

class EditorMenuActions {
  const EditorMenuActions({
    required this.newFile,
    required this.open,
    required this.fromClipboard,
    this.recent = const [],
    required this.openRecent,
    this.reopenClosed,
    this.save,
    this.saveAs,
    this.closeTab,
    this.find,
    this.replace,
    this.goToLine,
    this.foldAll,
    this.unfoldAll,
    this.togglePreview,
    required this.zoomIn,
    required this.zoomOut,
    required this.zoomReset,
  });

  final VoidCallback newFile;
  final VoidCallback open;
  final VoidCallback fromClipboard;
  final List<String> recent;
  final void Function(String path) openRecent;

  /// 닫은 파일 탭이 있을 때만.
  final VoidCallback? reopenClosed;

  // 문서가 있을 때만 (null 이면 흐리게).
  final VoidCallback? save;
  final VoidCallback? saveAs;
  final VoidCallback? closeTab;
  final VoidCallback? find;
  final VoidCallback? replace;
  final VoidCallback? goToLine;
  final VoidCallback? foldAll;
  final VoidCallback? unfoldAll;

  /// Markdown 문서일 때만.
  final VoidCallback? togglePreview;

  final VoidCallback zoomIn;
  final VoidCallback zoomOut;
  final VoidCallback zoomReset;
}

/// 편집 화면이 지금 동작을 올리는 곳.
class EditorMenuHub extends ValueNotifier<EditorMenuActions?> {
  EditorMenuHub() : super(null);
}

/// 메뉴 막대의 앱 메뉴와 Window 메뉴 사이에 넣을 메뉴들.
List<PlatformMenu> buildEditorMenus(AppLocalizations l10n, EditorMenuActions a) {
  PlatformMenuItem item(String label, VoidCallback? action, [MenuSerializableShortcut? shortcut]) =>
      PlatformMenuItem(label: label, onSelected: action, shortcut: action == null ? null : shortcut);
  const cmd = true;
  return [
    PlatformMenu(
      label: l10n.menuFile,
      menus: [
        PlatformMenuItemGroup(
          members: [
            item(l10n.actionNewFile, a.newFile, const SingleActivator(LogicalKeyboardKey.keyN, meta: cmd)),
            item(l10n.menuOpen, a.open, const SingleActivator(LogicalKeyboardKey.keyO, meta: cmd)),
            item(
              l10n.actionFromClipboard,
              a.fromClipboard,
              const SingleActivator(LogicalKeyboardKey.keyV, meta: cmd, shift: true),
            ),
            PlatformMenu(
              label: l10n.recentTitle,
              menus: [
                for (final path in a.recent.take(10))
                  PlatformMenuItem(label: _shortPath(path), onSelected: () => a.openRecent(path)),
                if (a.recent.isEmpty) PlatformMenuItem(label: l10n.menuRecentEmpty),
              ],
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(l10n.actionSave, a.save, const SingleActivator(LogicalKeyboardKey.keyS, meta: cmd)),
            item(l10n.menuSaveAs, a.saveAs, const SingleActivator(LogicalKeyboardKey.keyS, meta: cmd, shift: true)),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(l10n.actionCloseTab, a.closeTab, const SingleActivator(LogicalKeyboardKey.keyW, meta: cmd)),
            item(
              l10n.menuReopenClosed,
              a.reopenClosed,
              const SingleActivator(LogicalKeyboardKey.keyT, meta: cmd, shift: true),
            ),
          ],
        ),
      ],
    ),
    PlatformMenu(
      label: l10n.menuEdit,
      menus: [
        PlatformMenuItemGroup(
          members: [
            item(l10n.menuFind, a.find, const SingleActivator(LogicalKeyboardKey.keyF, meta: cmd)),
            item(l10n.menuReplace, a.replace, const SingleActivator(LogicalKeyboardKey.keyF, meta: cmd, alt: true)),
            item(l10n.menuGoToLine, a.goToLine, const SingleActivator(LogicalKeyboardKey.keyG, control: true)),
          ],
        ),
      ],
    ),
    PlatformMenu(
      label: l10n.menuView,
      menus: [
        PlatformMenuItemGroup(
          members: [
            item(l10n.menuZoomIn, a.zoomIn, const SingleActivator(LogicalKeyboardKey.equal, meta: cmd)),
            item(l10n.menuZoomOut, a.zoomOut, const SingleActivator(LogicalKeyboardKey.minus, meta: cmd)),
            item(l10n.menuZoomReset, a.zoomReset, const SingleActivator(LogicalKeyboardKey.digit0, meta: cmd)),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(l10n.menuFoldAll, a.foldAll, const SingleActivator(LogicalKeyboardKey.digit0, alt: true)),
            item(
              l10n.menuUnfoldAll,
              a.unfoldAll,
              const SingleActivator(LogicalKeyboardKey.digit0, alt: true, shift: true),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(
              l10n.actionPreview,
              a.togglePreview,
              const SingleActivator(LogicalKeyboardKey.keyM, meta: cmd, shift: true),
            ),
          ],
        ),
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
