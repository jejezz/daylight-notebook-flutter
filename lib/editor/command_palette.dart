// 명령 팔레트와 빠른 파일 전환 (FEATURES.md S-08). 한 창에 두 가지: 찾을 말이 `>` 로 시작하면 명령, 아니면 파일 (VS Code 와 같다).
//
// - 명령: 명령 등록부에서 지금 쓸 수 있는 것. 지금 언어의 이름·영어 이름·id 로 찾는다 ("sort" 로 "오름차순 정렬"). 단축키를 오른쪽에.
// - 파일: 열린 탭, 그다음 최근 파일. 파일 이름과 폴더로 찾는다.
// - 흐린 맞춤 (lib/core/search/fuzzy.dart, 한글 초성 포함). 찾을 말이 없으면 최근에 쓴 것 먼저.
// - ↑↓ 로 고르고 Enter, Esc 로 닫는다. 고른 것은 창을 닫은 뒤에 한다 (편집기에 포커스가 돌아온 뒤).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/search/fuzzy.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// 팔레트의 한 줄.
class PaletteItem {
  const PaletteItem({
    required this.id,
    required this.title,
    required this.run,
    this.detail,
    this.shortcut,
    this.alsoMatch = const [],
  });

  /// 최근에 쓴 것을 기억하는 이름 (명령 id, 파일 경로).
  final String id;
  final String title;

  /// 흐리게 덧붙이는 글 (폴더 등).
  final String? detail;

  /// 오른쪽 단축키 표기.
  final String? shortcut;

  /// [title] 말고도 맞춰 볼 이름 (영어 이름, id, 경로).
  final List<String> alsoMatch;
  final VoidCallback run;
}

/// 최근에 고른 것 (앱이 켜져 있는 동안). 앞이 가장 최근.
final _recent = <String>[];

/// 팔레트를 연다. [commandMode] 면 `>` 로 시작한다.
Future<void> showCommandPalette(
  BuildContext context, {
  required List<PaletteItem> Function() commands,
  required List<PaletteItem> Function() files,
  bool commandMode = false,
}) async {
  final chosen = await showDialog<PaletteItem>(
    context: context,
    barrierColor: Colors.black12,
    builder: (_) => _Palette(commands: commands, files: files, initial: commandMode ? '>' : ''),
  );
  if (chosen == null) return;
  _recent
    ..remove(chosen.id)
    ..insert(0, chosen.id);
  if (_recent.length > 50) _recent.removeLast();
  // 창이 닫히고 포커스가 돌아온 뒤에.
  WidgetsBinding.instance.addPostFrameCallback((_) => chosen.run());
}

class _Palette extends StatefulWidget {
  const _Palette({required this.commands, required this.files, required this.initial});

  final List<PaletteItem> Function() commands;
  final List<PaletteItem> Function() files;
  final String initial;

  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  static const _rowHeight = 32.0;
  static const _visibleRows = 10;

  late final _query = TextEditingController(text: widget.initial);
  late final List<PaletteItem> _commands = widget.commands();
  late final List<PaletteItem> _files = widget.files();
  final _scroll = ScrollController();
  var _index = 0;

  bool get _commandMode => _query.text.startsWith('>');

  /// 맞는 것을 점수 순으로 (같으면 최근에 쓴 것, 그다음 원래 순서).
  List<(PaletteItem, FuzzyMatch)> get _matches {
    final source = _commandMode ? _commands : _files;
    final q = _commandMode ? _query.text.substring(1).trim() : _query.text.trim();
    final found = <(PaletteItem, FuzzyMatch, int)>[];
    for (final (i, item) in source.indexed) {
      final m = fuzzyMatchAny(q, [item.title, ...item.alsoMatch]);
      if (m != null) found.add((item, m, i));
    }
    int recency(PaletteItem it) {
      final r = _recent.indexOf(it.id);
      return r < 0 ? 1 << 20 : r;
    }

    found.sort((a, b) {
      if (q.isNotEmpty) {
        final byScore = b.$2.score - a.$2.score;
        if (byScore != 0) return byScore;
      }
      final byRecent = recency(a.$1) - recency(b.$1);
      return byRecent != 0 ? byRecent : a.$3 - b.$3;
    });
    return [for (final (item, m, _) in found) (item, m)];
  }

  void _move(int delta, int count) {
    if (count == 0) return;
    setState(() => _index = (_index + delta) % count);
    final top = _index * _rowHeight;
    final view = _scroll.hasClients ? _scroll.position.viewportDimension : 0;
    if (_scroll.hasClients) {
      if (top < _scroll.offset) _scroll.jumpTo(top);
      if (top + _rowHeight > _scroll.offset + view) _scroll.jumpTo(top + _rowHeight - view);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final matches = _matches;
    if (_index >= matches.length) _index = matches.isEmpty ? 0 : matches.length - 1;
    return Align(
      alignment: const Alignment(0, -0.75),
      child: Material(
        key: const ValueKey('command-palette'),
        elevation: 8,
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 600,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1, matches.length),
                    const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1, matches.length),
                  },
                  child: TextField(
                    key: const ValueKey('command-palette-query'),
                    controller: _query,
                    autofocus: true,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: _commandMode ? l10n.paletteCommandHint : l10n.paletteFileHint,
                    ),
                    onChanged: (_) => setState(() => _index = 0),
                    onSubmitted: (_) {
                      if (matches.isNotEmpty) Navigator.pop(context, matches[_index].$1);
                    },
                  ),
                ),
              ),
              if (matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                  child: Text(
                    l10n.paletteNothing,
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: _rowHeight * _visibleRows),
                  child: ListView.builder(
                    controller: _scroll,
                    shrinkWrap: true,
                    itemCount: matches.length,
                    itemExtent: _rowHeight,
                    itemBuilder: (context, i) {
                      final (item, m) = matches[i];
                      final selected = i == _index;
                      final fg = selected ? scheme.onSecondaryContainer : scheme.onSurface;
                      return InkWell(
                        onTap: () => Navigator.pop(context, item),
                        child: Container(
                          color: selected ? scheme.secondaryContainer : null,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text.rich(
                                  _highlighted(item.title, m.positions, fg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (item.detail case final detail?) ...[
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    detail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                  ),
                                ),
                              ] else
                                const Spacer(),
                              if (item.shortcut case final shortcut?)
                                Text(
                                  shortcut,
                                  style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),
      ),
    );
  }

  static TextSpan _highlighted(String text, List<int> positions, Color color) {
    final bold = positions.toSet();
    return TextSpan(
      style: TextStyle(color: color),
      children: [
        for (var i = 0; i < text.length; i++)
          TextSpan(
            text: text[i],
            style: bold.contains(i) ? const TextStyle(fontWeight: FontWeight.w800) : null,
          ),
      ],
    );
  }
}
