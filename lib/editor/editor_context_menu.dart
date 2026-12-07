// 편집기의 오른쪽 클릭 메뉴. 잘라내기·복사·붙여넣기·모두 선택은 편집기가 직접 하고(단축키와 같은 동작),
// 나머지는 명령 등록부(editor_commands.dart)에서 id 로 고른다: 이름·단축키·흐림은 명령이 정한다.
//
// 편집기(포크)는 오른쪽 클릭을 받으면 SelectionToolbarController 를 부를 뿐이라 메뉴는 여기서 만든다.
// 오른쪽 클릭은 커서와 선택을 옮기지 않는다.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import '../commands/command.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import 'editor_commands.dart';

class EditorContextMenu extends StatefulWidget {
  const EditorContextMenu({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.readOnly,
    required this.commands,
    required this.builder,
  });

  final CodeLineEditingController controller;

  /// 메뉴가 닫히면 포커스를 돌려줄 곳.
  final FocusNode focusNode;
  final bool readOnly;

  /// 메뉴를 열 때 부른다: 이 문서를 지금 문서로 만들고 그 명령 목록을 돌려준다 (분할 화면의 다른 쪽을 눌렀을 때).
  final CommandRegistry Function() commands;

  final Widget Function(SelectionToolbarController toolbar) builder;

  @override
  State<EditorContextMenu> createState() => _EditorContextMenuState();
}

class _EditorContextMenuState extends State<EditorContextMenu> implements SelectionToolbarController {
  final _menu = MenuController();

  /// 메뉴가 열리면 포커스를 받는 보이지 않는 자리: Esc 와 화살표가 메뉴에 듣는다.
  final _menuFocus = FocusNode(debugLabel: 'editor-context-menu');
  CommandRegistry? _commands;

  @override
  void dispose() {
    _menuFocus.dispose();
    super.dispose();
  }

  @override
  void show({
    required BuildContext context,
    required CodeLineEditingController controller,
    required TextSelectionToolbarAnchors anchors,
    Rect? renderRect,
    required LayerLink layerLink,
    required ValueNotifier<bool> visibility,
  }) {
    final box = this.context.findRenderObject()! as RenderBox;
    final position = box.globalToLocal(anchors.primaryAnchor);
    if (_menu.isOpen) _menu.close();
    setState(() => _commands = widget.commands());
    _menu.open(position: position);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menu.isOpen) _menuFocus.requestFocus();
    });
  }

  /// 편집기가 부르지만 아무것도 하지 않는다: 닫는 일은 [MenuAnchor] (편집기 바깥)와
  /// [_closeOnPress] (편집기 안)가 한다.
  @override
  void hide(BuildContext context) {}

  /// 편집기는 [MenuAnchor] 의 자식이라 그 안을 눌러도 "바깥"이 아니다: 여기서 닫는다.
  /// 오른쪽 클릭은 [show] 가 누른 자리에 다시 연다.
  void _closeOnPress(PointerDownEvent event) {
    if (event.buttons != kSecondaryButton && _menu.isOpen) _menu.close();
  }

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menu,
      childFocusNode: widget.focusNode,
      menuChildren: _items(context),
      child: Listener(onPointerDown: _closeOnPress, child: widget.builder(this)),
    );
  }

  List<Widget> _items(BuildContext context) {
    final commands = _commands;
    if (commands == null) return const [];
    final l10n = AppLocalizations.of(context);
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    final c = widget.controller;
    final editable = !widget.readOnly;
    String keys(String letter) => mac ? '⌘$letter' : 'Ctrl+$letter';

    Widget item(String id, String label, String? shortcut, VoidCallback? onPressed) => MenuItemButton(
      key: ValueKey('context-menu-$id'),
      trailingIcon: shortcut == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(shortcut, style: Theme.of(context).textTheme.bodySmall),
            ),
      onPressed: onPressed,
      child: Text(label),
    );

    Widget command(String id) {
      final it = commands[id];
      return item(
        id,
        it.label(l10n),
        it.primaryKey(mac: mac)?.label(mac: mac),
        // 메뉴가 떠 있는 동안 상태가 바뀌었을 수 있다: 누를 때 다시 만든 명령으로 (탭 메뉴와 같다).
        it.enabled
            ? () {
                final now = widget.commands()[id];
                if (now.enabled) now.run();
              }
            : null,
      );
    }

    Widget submenu(String id, String label, List<List<String>> groups) => SubmenuButton(
      key: ValueKey('context-menu-$id'),
      submenuIcon: const WidgetStatePropertyAll(AppIcon(AppIcons.caretRight, size: 14)),
      menuChildren: [
        for (final (i, group) in groups.indexed) ...[if (i > 0) const Divider(height: 8), ...group.map(command)],
      ],
      child: Text(label),
    );

    return [
      Focus(focusNode: _menuFocus, child: const SizedBox.shrink()),
      item('cut', l10n.menuCut, keys('X'), editable ? c.cut : null),
      item('copy', l10n.menuCopy, keys('C'), c.copy),
      item('paste', l10n.menuPaste, keys('V'), editable ? c.paste : null),
      item('selectAll', l10n.menuSelectAll, keys('A'), c.selectAll),
      const Divider(height: 8),
      submenu('case', l10n.menuCase, const [
        [CommandIds.upperCase, CommandIds.lowerCase, CommandIds.titleCase],
        [
          CommandIds.camelCase,
          CommandIds.pascalCase,
          CommandIds.snakeCase,
          CommandIds.kebabCase,
          CommandIds.constantCase,
        ],
      ]),
      submenu('lines', l10n.menuLines, const [
        [CommandIds.sortLines, CommandIds.sortLinesDescending, CommandIds.sortLinesIgnoreCase],
        [CommandIds.removeDuplicateLines, CommandIds.removeEmptyLines, CommandIds.trimTrailing],
        [CommandIds.joinLines, CommandIds.duplicateLines],
      ]),
      submenu('convert', l10n.menuConvert, const [
        [CommandIds.base64Encode, CommandIds.base64Decode, CommandIds.urlEncode, CommandIds.urlDecode],
        [CommandIds.timestampToDate, CommandIds.dateToTimestamp],
        [CommandIds.hashes],
      ]),
      // 이 언어에서 쓸 수 있는 것만 보인다 (일반 글에는 주석도 정렬도 없다).
      for (final id in [CommandIds.toggleComment, CommandIds.toggleBlockComment, CommandIds.formatDocument])
        if (commands[id].enabled) command(id),
    ];
  }
}
