// JSON·XML 트리 보기 (FEATURES.md W-06). 마디를 펴고 접고, 고른 마디의 경로(JSONPath·XPath)를 복사하고,
// 두 번 누르거나 "원문으로"로 편집기의 그 자리에 간다. 읽지 못하면 줄·열과 이유를 보이고 그 자리로 갈 수 있다.
// 펼친 마디만 한 줄씩 늘어놓아(줄 높이 고정) 마디가 많아도 보이는 것만 그린다. 큰 글(512 KB 초과)은 다른 isolate 에서 읽는다.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/text/formatters.dart';
import '../core/text/tree.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

enum StructureFormat { json, xml }

class StructureView extends StatefulWidget {
  const StructureView({super.key, required this.text, required this.format, required this.onReveal});

  final String text;
  final StructureFormat format;

  /// 원문의 [offset] 으로 간다 (편집기로).
  final ValueChanged<int> onReveal;

  static const _isolateChars = 512 * 1024;

  @override
  State<StructureView> createState() => _StructureViewState();
}

typedef _Input = ({String text, StructureFormat format});

TreeResult _parse(_Input input) =>
    input.format == StructureFormat.json ? parseJsonTree(input.text) : parseXmlTree(input.text);

class _StructureViewState extends State<StructureView> {
  TreeResult? _result;
  final Set<TreeNode> _expanded = Set.identity();
  List<(TreeNode, int)> _rows = const [];
  TreeNode? _selected;
  int _token = 0;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    unawaited(_reparse());
  }

  @override
  void didUpdateWidget(StructureView old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.format != widget.format) unawaited(_reparse());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reparse() async {
    final token = ++_token;
    final input = (text: widget.text, format: widget.format);
    final result = widget.text.length > StructureView._isolateChars ? await compute(_parse, input) : _parse(input);
    if (!mounted || token != _token) return;
    setState(() {
      // 고치는 동안에도 펼친 모양을 지키려고, 경로가 같은 마디를 다시 편다.
      final keep = {for (final n in _expanded) _path(n)};
      final selected = _selected == null ? null : _path(_selected!);
      _result = result;
      _expanded.clear();
      _selected = null;
      final root = result.root;
      if (root != null) {
        void walk(TreeNode n, int depth) {
          final p = _path(n);
          if (n.children.isNotEmpty && (keep.isEmpty ? depth < 2 : keep.contains(p))) _expanded.add(n);
          if (p == selected) _selected = n;
          for (final c in n.children) {
            walk(c, depth + 1);
          }
        }

        walk(root, 0);
      }
      _flatten();
    });
  }

  String _path(TreeNode n) => widget.format == StructureFormat.json ? jsonPathOf(n) : xmlPathOf(n);

  /// 보이는 마디들 (펼친 것의 자식만). XML 문서 마디는 보이지 않고 그 자식부터.
  void _flatten() {
    final rows = <(TreeNode, int)>[];
    void walk(TreeNode n, int depth) {
      rows.add((n, depth));
      if (_expanded.contains(n)) {
        for (final c in n.children) {
          walk(c, depth + 1);
        }
      }
    }

    final root = _result?.root;
    if (root != null) {
      if (widget.format == StructureFormat.xml) {
        for (final c in root.children) {
          walk(c, 0);
        }
      } else {
        walk(root, 0);
      }
    }
    _rows = rows;
  }

  void _toggle(TreeNode n) => setState(() {
    if (!_expanded.remove(n)) _expanded.add(n);
    _flatten();
  });

  void _all({required bool expand}) => setState(() {
    _expanded.clear();
    if (expand) {
      void walk(TreeNode n) {
        if (n.children.isNotEmpty) _expanded.add(n);
        n.children.forEach(walk);
      }

      if (_result?.root case final root?) walk(root);
    } else if (widget.format == StructureFormat.xml && _result?.root != null) {
      _expanded.add(_result!.root!);
    }
    _flatten();
  });

  Future<void> _copyPath() async {
    final node = _selected;
    if (node == null) return;
    await Clipboard.setData(ClipboardData(text: _path(node)));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).treePathCopied)));
  }

  String _errorText(AppLocalizations l10n, FormatError e) {
    final before = widget.text.substring(0, e.offset.clamp(0, widget.text.length));
    final line = '\n'.allMatches(before).length + 1;
    final column = e.offset - (before.lastIndexOf('\n') + 1) + 1;
    final why = switch (e.kind) {
      FormatErrorKind.unexpected => l10n.formatUnexpected(e.found),
      FormatErrorKind.unexpectedEnd => l10n.formatUnexpectedEnd,
      FormatErrorKind.mismatchedTag => l10n.formatMismatchedTag(e.found, e.expected),
    };
    return l10n.treeError(line, column, why);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = _result;
    if (result == null) return const SizedBox.expand();
    if (result.error case final e?) {
      return ColoredBox(
        color: scheme.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_errorText(l10n, e), key: const ValueKey('tree-error'), textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  key: const ValueKey('tree-error-reveal'),
                  onPressed: () => widget.onReveal(e.offset),
                  child: Text(l10n.treeRevealError),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final settings = EditorSettingsScope.maybeOf(context);
    final style = editorTextStyle(
      settings?.zoom ?? 1,
      settings?.font ?? const EditorFont(),
    ).copyWith(color: scheme.onSurface, height: 1.3);
    final measure = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final rowHeight = measure.height.ceilToDouble() + 6;
    final indent = measure.width * 2.5;
    measure.dispose();
    final keyStyle = style.copyWith(color: scheme.primary);
    final muted = style.copyWith(color: scheme.onSurfaceVariant);
    final stringStyle = style.copyWith(color: scheme.tertiary);

    List<InlineSpan> label(TreeNode n) {
      final name = n.name;
      final isArrayItem = n.parent?.kind == TreeKind.array;
      final head = <InlineSpan>[
        if (widget.format == StructureFormat.json && (name != null || isArrayItem))
          TextSpan(text: isArrayItem ? '[${n.index}]  ' : '$name: ', style: isArrayItem ? muted : keyStyle),
      ];
      String short(String v) => v.length > 200 ? '${v.substring(0, 200)}…' : v.replaceAll('\n', '⏎');
      return switch (n.kind) {
        TreeKind.object => [...head, TextSpan(text: '{${n.children.length}}', style: muted)],
        TreeKind.array => [...head, TextSpan(text: '[${n.children.length}]', style: muted)],
        TreeKind.string => [...head, TextSpan(text: '"${short(n.value!)}"', style: stringStyle)],
        TreeKind.number || TreeKind.boolean || TreeKind.nul => [...head, TextSpan(text: n.value, style: style)],
        TreeKind.element => [
          TextSpan(text: '<$name>', style: keyStyle),
          // 글 하나만 든 요소는 그 글을 옆에.
          if (n.children.where((c) => c.kind != TreeKind.attribute).toList() case [final only]
              when only.kind == TreeKind.text)
            TextSpan(text: '  ${short(only.value!)}', style: stringStyle)
          else if (n.children.isNotEmpty)
            TextSpan(text: '  ${n.children.length}', style: muted),
        ],
        TreeKind.attribute => [
          TextSpan(text: '@$name = ', style: keyStyle),
          TextSpan(text: '"${short(n.value!)}"', style: stringStyle),
        ],
        TreeKind.text => [TextSpan(text: short(n.value!), style: name == '#cdata' ? muted : style)],
        TreeKind.raw => [
          TextSpan(text: name == '#comment' ? '<!-- ${short(n.value!)} -->' : short(n.value!), style: muted),
        ],
      };
    }

    Widget row(BuildContext context, int i) {
      final (node, depth) = _rows[i];
      final open = _expanded.contains(node);
      final selected = identical(node, _selected);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selected = node),
        onDoubleTap: () => widget.onReveal(node.offset),
        child: Container(
          color: selected ? scheme.primary.withValues(alpha: 0.18) : null,
          padding: EdgeInsets.only(left: AppSpacing.sm + indent * depth),
          child: Row(
            children: [
              SizedBox(
                width: indent,
                child: node.children.isEmpty
                    ? null
                    : GestureDetector(
                        key: ValueKey('tree-caret-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _toggle(node),
                        child: AppIcon(open ? AppIcons.caretDown : AppIcons.caretRight, size: 12),
                      ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(children: label(node)),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final selected = _selected;
    return ColoredBox(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  key: const ValueKey('tree-expand-all'),
                  onPressed: () => _all(expand: true),
                  child: Text(l10n.treeExpandAll),
                ),
                TextButton(
                  key: const ValueKey('tree-collapse-all'),
                  onPressed: () => _all(expand: false),
                  child: Text(l10n.treeCollapseAll),
                ),
                TextButton(
                  key: const ValueKey('tree-copy-path'),
                  onPressed: selected == null ? null : () => unawaited(_copyPath()),
                  child: Text(l10n.treeCopyPath),
                ),
                TextButton(
                  key: const ValueKey('tree-reveal'),
                  onPressed: selected == null ? null : () => widget.onReveal(selected.offset),
                  child: Text(l10n.treeReveal),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              child: ListView.builder(
                key: const ValueKey('tree-rows'),
                controller: _scroll,
                itemExtent: rowHeight,
                itemCount: _rows.length,
                itemBuilder: row,
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
            child: Text(
              selected == null ? l10n.treeHint : _path(selected),
              key: const ValueKey('tree-path'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
