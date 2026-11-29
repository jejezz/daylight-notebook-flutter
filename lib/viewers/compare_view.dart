// 두 글 나란히 비교 (FEATURES.md W-07). 왼쪽·오른쪽 줄을 맞춰 늘어놓고 지운 줄·넣은 줄·바뀐 줄을 칠한다 (바뀐 줄은
// 다른 부분을 더 진하게). 다음·이전 차이(F7·⇧F7, Alt+↓·↑, 단추)로 오가고, 공백 무시·좌우 바꾸기·다시 비교.
// 줄 높이가 같아 줄이 많아도 보이는 것만 그린다. 큰 글(합쳐 2만 줄 초과)은 다른 isolate 에서 비교한다.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/text/diff.dart';
import '../editor/compare_data.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class CompareView extends StatefulWidget {
  const CompareView({super.key, required this.data});

  final CompareData data;

  static const _isolateLines = 20000;

  @override
  State<CompareView> createState() => _CompareViewState();
}

typedef _Input = ({List<String> left, List<String> right, bool ignoreWhitespace});

DiffResult _diff(_Input i) => diffLines(i.left, i.right, ignoreWhitespace: i.ignoreWhitespace);

class _CompareViewState extends State<CompareView> {
  List<String> _left = const [];
  List<String> _right = const [];
  DiffResult? _result;
  int _block = -1;
  int _token = 0;
  bool _refreshing = false;
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'compare');
  double _rowHeight = 20;

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_recompute);
    unawaited(_recompute());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(CompareView old) {
    super.didUpdateWidget(old);
    if (!identical(old.data, widget.data)) {
      old.data.removeListener(_recompute);
      widget.data.addListener(_recompute);
      unawaited(_recompute());
    }
  }

  @override
  void dispose() {
    widget.data.removeListener(_recompute);
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _recompute() async {
    final token = ++_token;
    final d = widget.data;
    final left = d.left.text.split('\n'), right = d.right.text.split('\n');
    final input = (left: left, right: right, ignoreWhitespace: d.ignoreWhitespace);
    final result = left.length + right.length > CompareView._isolateLines ? await compute(_diff, input) : _diff(input);
    if (!mounted || token != _token) return;
    setState(() {
      _left = left;
      _right = right;
      _result = result;
      _block = -1;
    });
  }

  void _go(int step) {
    final blocks = _result?.blocks ?? const [];
    if (blocks.isEmpty) return;
    setState(() => _block = _block < 0 ? (step > 0 ? 0 : blocks.length - 1) : (_block + step) % blocks.length);
    if (_block < 0) _block += blocks.length;
    // 차이의 첫 줄을 화면 위에서 1/4 쯤에.
    if (_scroll.hasClients) {
      final p = _scroll.position;
      final target = blocks[_block].start * _rowHeight - p.viewportDimension / 4;
      _scroll.jumpTo(target.clamp(0, p.maxScrollExtent));
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.f7 ||
        (keys.isAltPressed && (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowUp))) {
      _go(keys.isShiftPressed || k == LogicalKeyboardKey.arrowUp ? -1 : 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await widget.data.refresh();
    if (mounted) setState(() => _refreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = _result;
    if (result == null) return const SizedBox.expand();
    final settings = EditorSettingsScope.maybeOf(context);
    final style = editorTextStyle(
      settings?.zoom ?? 1,
      settings?.font ?? const EditorFont(),
    ).copyWith(color: scheme.onSurface, height: 1.3);
    final measure = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final charWidth = measure.width;
    _rowHeight = measure.height.ceilToDouble() + 4;
    measure.dispose();
    final numberWidth =
        charWidth * ('${_left.length > _right.length ? _left.length : _right.length}'.length + 1) + AppSpacing.sm * 2;
    final dark = theme.brightness == Brightness.dark;
    final removed = (dark ? Colors.red.shade400 : Colors.red.shade300).withValues(alpha: 0.22);
    final added = (dark ? Colors.green.shade400 : Colors.green.shade300).withValues(alpha: 0.22);
    final changed = (dark ? Colors.amber.shade400 : Colors.amber.shade300).withValues(alpha: 0.22);
    final strong = (dark ? Colors.amber.shade300 : Colors.amber.shade600).withValues(alpha: 0.45);
    final numberStyle = style.copyWith(color: scheme.onSurfaceVariant);
    final current = _block >= 0 && _block < result.blocks.length ? result.blocks[_block] : null;

    Widget side(DiffRow row, {required bool isLeft}) {
      final line = isLeft ? row.left : row.right;
      final lines = isLeft ? _left : _right;
      final Color? background = switch (row.kind) {
        _ when line == null => scheme.surfaceContainerLow,
        DiffKind.removed => removed,
        DiffKind.added => added,
        DiffKind.changed => changed,
        DiffKind.same => null,
      };
      final text = line == null ? '' : lines[line];
      InlineSpan content = TextSpan(text: text, style: style);
      if (row.kind == DiffKind.changed && line != null) {
        final other = isLeft ? _right[row.right!] : _left[row.left!];
        final span = isLeft ? changedSpan(text, other) : changedSpan(other, text);
        final end = isLeft ? span.leftEnd : span.rightEnd;
        if (end > span.start) {
          content = TextSpan(
            style: style,
            children: [
              TextSpan(text: text.substring(0, span.start)),
              TextSpan(
                text: text.substring(span.start, end),
                style: TextStyle(backgroundColor: strong),
              ),
              TextSpan(text: text.substring(end)),
            ],
          );
        }
      }
      return Expanded(
        child: Container(
          color: background,
          child: Row(
            children: [
              SizedBox(
                width: numberWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  child: Text(line == null ? '' : '${line + 1}', style: numberStyle, textAlign: TextAlign.right),
                ),
              ),
              Expanded(child: Text.rich(content, maxLines: 1, softWrap: false, overflow: TextOverflow.clip)),
            ],
          ),
        ),
      );
    }

    Widget row(BuildContext context, int i) {
      final r = result.rows[i];
      final inCurrent = current != null && i >= current.start && i < current.end;
      return DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: inCurrent ? Border(left: BorderSide(color: scheme.primary, width: 3)) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            side(r, isLeft: true),
            VerticalDivider(width: 1, color: scheme.outlineVariant),
            side(r, isLeft: false),
          ],
        ),
      );
    }

    final blocks = result.blocks.length;
    final summary = blocks == 0 ? l10n.compareSame : l10n.compareSummary(blocks, result.removed, result.added);
    Widget title(String text) => Expanded(
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
    );

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: ColoredBox(
        color: scheme.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              child: Wrap(
                spacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    key: const ValueKey('compare-previous'),
                    tooltip: '${l10n.comparePrevious} (⇧F7)',
                    icon: const AppIcon(AppIcons.arrowUp),
                    onPressed: blocks == 0 ? null : () => _go(-1),
                  ),
                  IconButton(
                    key: const ValueKey('compare-next'),
                    tooltip: '${l10n.compareNext} (F7)',
                    icon: const AppIcon(AppIcons.arrowDown),
                    onPressed: blocks == 0 ? null : () => _go(1),
                  ),
                  if (blocks > 0)
                    Text(
                      l10n.comparePosition(_block < 0 ? 0 : _block + 1, blocks),
                      key: const ValueKey('compare-position'),
                      style: theme.textTheme.bodySmall,
                    ),
                  FilterChip(
                    key: const ValueKey('compare-whitespace'),
                    label: Text(l10n.compareIgnoreWhitespace),
                    selected: widget.data.ignoreWhitespace,
                    showCheckmark: false,
                    onSelected: (v) => widget.data.ignoreWhitespace = v,
                  ),
                  TextButton(
                    key: const ValueKey('compare-swap'),
                    onPressed: widget.data.swap,
                    child: Text(l10n.compareSwap),
                  ),
                  TextButton(
                    key: const ValueKey('compare-refresh'),
                    onPressed: widget.data.reload == null || _refreshing ? null : () => unawaited(_refresh()),
                    child: Text(l10n.compareRefresh),
                  ),
                  Text(summary, key: const ValueKey('compare-summary'), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
              child: Row(
                children: [
                  title(widget.data.left.title),
                  const SizedBox(width: AppSpacing.md),
                  title(widget.data.right.title),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Scrollbar(
                controller: _scroll,
                child: ListView.builder(
                  key: const ValueKey('compare-rows'),
                  controller: _scroll,
                  itemExtent: _rowHeight,
                  itemCount: result.rows.length,
                  itemBuilder: row,
                ),
              ),
            ),
            if (result.truncated) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                child: Text(l10n.compareTruncated, style: theme.textTheme.bodySmall?.copyWith(color: scheme.tertiary)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
