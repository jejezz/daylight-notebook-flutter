// 단축키 목록 (FEATURES.md A-03 의 목록 부분, 바꾸기는 M5). 명령 등록부의 키를 그대로 보이므로 메뉴·팔레트와 늘 같다.
// 끝에 편집기(포크)가 직접 받는 키를 덧붙인다 — 등록부에 없어서 따로 적는다. 지금 플랫폼의 키만 보인다.

import 'package:flutter/material.dart';

import '../commands/command.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/dialog_body.dart';

/// 편집기가 직접 받는 키 (re_editor 기본표와 editor_shortcuts.dart). 바뀌면 함께 고친다.
List<(String, String, String)> _editorKeys(AppLocalizations l) => [
  (l.shortcutsUndoRedo, '⌘Z · ⇧⌘Z', 'Ctrl+Z · Ctrl+Shift+Z'),
  (l.shortcutsWordMove, '⌥←→ · ⌥⇧←→', 'Ctrl+←→ · Ctrl+Shift+←→'),
  (l.shortcutsLineEdges, '⌘←→ · ⌘↑↓', 'Home·End · Ctrl+Home·End'),
  (l.shortcutsMoveLines, '⌥↑ · ⌥↓', 'Alt+↑ · Alt+↓'),
  (l.shortcutsDeleteLine, '⌘D', 'Ctrl+D'),
  (l.shortcutsSelectLine, '⌘L', 'Ctrl+L'),
  (l.shortcutsFindNext, 'Enter · ⇧Enter', 'Enter · Shift+Enter'),
];

Future<void> showShortcutList(BuildContext context, CommandRegistry commands, {required bool mac}) => showDialog<void>(
  context: context,
  builder: (_) => _ShortcutList(commands: commands, mac: mac),
);

class _ShortcutList extends StatefulWidget {
  const _ShortcutList({required this.commands, required this.mac});

  final CommandRegistry commands;
  final bool mac;

  @override
  State<_ShortcutList> createState() => _ShortcutListState();
}

class _ShortcutListState extends State<_ShortcutList> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// 명령 id 의 앞부분으로 묶는다.
  static String _section(String id) => id.split('.').first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final q = _query.text.trim().toLowerCase();
    bool hit(String name, String keys) => q.isEmpty || name.toLowerCase().contains(q) || keys.toLowerCase().contains(q);

    final titles = {
      'file': l10n.menuFile,
      'edit': l10n.menuEdit,
      'view': l10n.menuView,
      'app': l10n.shortcutsSectionApp,
    };
    final sections = <String, List<(String, String)>>{};
    for (final c in widget.commands.all) {
      final keys = c.keysFor(mac: widget.mac);
      if (keys.isEmpty) continue;
      final name = c.label(l10n);
      final label = [for (final k in keys) k.label(mac: widget.mac)].join(', ');
      if (!hit(name, label)) continue;
      (sections[_section(c.id)] ??= []).add((name, label));
    }
    final editor = [
      for (final (name, macKeys, otherKeys) in _editorKeys(l10n))
        if (hit(name, widget.mac ? macKeys : otherKeys)) (name, widget.mac ? macKeys : otherKeys),
    ];

    Widget row((String, String) r) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(r.$1)),
          const SizedBox(width: AppSpacing.md),
          Text(
            r.$2,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return AlertDialog(
      title: Text(l10n.shortcutsTitle),
      contentPadding: const EdgeInsets.only(top: 16),
      actionsPadding: DialogBody.actionsPadding,
      content: SizedBox(
        width: 568,
        height: 480,
        child: DialogBody(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, AppSpacing.md),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('shortcuts-search'),
              controller: _query,
              autofocus: true,
              decoration: InputDecoration(hintText: l10n.shortcutsSearch, isDense: true),
              onChanged: (_) => setState(() {}),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final id in ['file', 'edit', 'view', 'app'])
                    if (sections[id] case final rows?) ...[heading(titles[id]!), ...rows.map(row)],
                  if (editor.isNotEmpty) ...[heading(l10n.shortcutsSectionEditor), ...editor.map(row)],
                  if (sections.isEmpty && editor.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(l10n.shortcutsNone, textAlign: TextAlign.center),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.shortcutsHint,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonClose))],
    );
  }
}
