// 초대형 글 보기 (FEATURES.md W-09). 50 MB 넘는 글 파일을 읽기 전용으로: 줄 번호와 글, 한 줄씩 (줄 바꿈 없음).
// 줄 색인은 다른 isolate 에서 하고 (huge_text.dart), 색인하는 동안 센 줄까지 보이고 스크롤이 늘어난다.
// 줄을 누르면 고르고 Shift+누르기로 늘린다. ⌘C·Ctrl+C 는 고른 줄 가운데 읽어 둔 것을 복사한다.
// 위 칸: 줄로 가기(⌃G 가 이 칸으로), 인코딩 바꾸기(앞부분만 보고 정했으므로).
// 찾기(Q-07, ⌘F·Ctrl+F): 다른 isolate 에서 파일을 끝까지 훑으며 찾은 것을 조금씩 받는다 (huge_search.dart).
// Enter·F3 다음, Shift+Enter·⇧F3 이전 — 고른 줄 다음(앞)의 일치로 가고, 끝에서 돈다. 찾은 곳은 줄 안에서 칠한다.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/document/huge_text.dart';
import '../core/document/text_format.dart';
import '../core/search/huge_search.dart';
import '../core/search/search_query.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../editor/huge_file.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class HugeTextView extends StatefulWidget {
  const HugeTextView({super.key, required this.path, required this.file, required this.length, this.modified});

  final String path;
  final HugeFile file;
  final int length;
  final DateTime? modified;

  @override
  State<HugeTextView> createState() => _HugeTextViewState();
}

class _HugeTextViewState extends State<HugeTextView> {
  late LineIndex _index;
  late HugeTextSource _source;
  void Function()? _stopIndexing;
  final _scroll = ScrollController();
  final _horizontal = ScrollController();
  final _focus = FocusNode(debugLabel: 'huge');
  final _goTo = TextEditingController();
  final _goToFocus = FocusNode(debugLabel: 'huge-goto');
  double _rowHeight = 20;
  int _longest = 80;
  int? _anchor;
  int? _selected;
  String? _message;

  // ── 찾기 (Q-07)
  final _find = TextEditingController();
  final _findFocus = FocusNode(debugLabel: 'huge-find');
  bool _caseSensitive = false;
  bool _regex = false;
  bool _wholeWord = false;
  SearchQuery? _searched;
  final List<HugeHit> _hits = [];
  bool _searching = false;
  bool _truncated = false;
  int _scanned = 0;
  int _current = -1;
  int _pendingStep = 0;
  String? _findError;
  void Function()? _stopSearch;

  @override
  void initState() {
    super.initState();
    _start();
    widget.file.addListener(_restart);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _start() {
    _index = LineIndex()..checkpoints[0] = widget.file.bomLength;
    _source = HugeTextSource(widget.path, index: _index, encoding: widget.file.encoding, start: widget.file.bomLength)
      ..onLoaded = _onChange;
    unawaited(
      indexLines(
        widget.path,
        _index,
        encoding: widget.file.encoding,
        start: widget.file.bomLength,
        onProgress: _onChange,
      ).then((stop) {
        if (mounted) {
          _stopIndexing = stop;
        } else {
          stop();
        }
      }),
    );
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  void _stop() {
    _stopIndexing?.call();
    _stopIndexing = null;
    _stopSearch?.call();
    _stopSearch = null;
    unawaited(_source.close());
  }

  void _restart() {
    _stop();
    setState(() {
      _hits.clear();
      _searched = null;
      _current = -1;
      _start();
    });
  }

  SearchQuery get _query =>
      SearchQuery(_find.text, caseSensitive: _caseSensitive, regex: _regex, wholeWord: _wholeWord);

  /// 찾기를 (다시) 시작한다. 정규식이 틀리면 알리고 하지 않는다.
  Future<void> _search() async {
    final query = _query;
    _stopSearch?.call();
    _stopSearch = null;
    if (query.pattern.isEmpty) {
      setState(() {
        _hits.clear();
        _searched = null;
        _current = -1;
        _findError = null;
      });
      return;
    }
    try {
      query.compile();
    } on FormatException catch (e) {
      setState(() => _findError = AppLocalizations.of(context).hugeBadRegex(e.message));
      return;
    }
    setState(() {
      _findError = null;
      _searched = query;
      _hits.clear();
      _current = -1;
      _searching = true;
      _truncated = false;
      _scanned = 0;
    });
    final stop = await searchHugeFile(
      widget.path,
      encoding: widget.file.encoding,
      start: widget.file.bomLength,
      query: query,
      onProgress: (p) {
        if (!mounted || _searched != query) return;
        setState(() {
          _hits.addAll(p.hits);
          _scanned = p.scannedBytes;
          _searching = !p.done;
          _truncated = p.truncated;
        });
        // 찾기를 시작하며 누른 "다음"·"이전": 처음 닿는 것으로 간다 (이전은 다 찾은 뒤).
        if (_pendingStep != 0 && _hits.isNotEmpty && (p.done || _pendingStep > 0)) {
          final step = _pendingStep;
          _pendingStep = 0;
          _step(step);
        } else if (p.done) {
          _pendingStep = 0;
        }
      },
    );
    if (!mounted || _searched != query) {
      stop();
      return;
    }
    _stopSearch = stop;
  }

  /// 다음(+1)·이전(-1) 일치로. 찾은 것과 찾을 말이 다르면 먼저 찾는다.
  void _next(int step) {
    if (_searched != _query) {
      _pendingStep = step;
      unawaited(_search());
      return;
    }
    if (_hits.isEmpty) {
      if (_searching) _pendingStep = step;
      return;
    }
    _step(step);
  }

  void _step(int step) {
    final hits = _hits;
    int target;
    if (_current >= 0 && _current < hits.length) {
      target = (_current + step) % hits.length;
    } else {
      // 고른 줄 다음(이전)의 첫 일치.
      final line = _selected ?? -1;
      target = step > 0 ? hits.indexWhere((h) => h.line > line) : hits.lastIndexWhere((h) => line < 0 || h.line < line);
      if (target < 0) target = step > 0 ? 0 : hits.length - 1;
    }
    final hit = hits[target];
    setState(() {
      _current = target;
      _anchor = _selected = hit.line;
    });
    _reveal(hit.line);
  }

  /// [line] 의 일치들 (_hits 는 줄 차례).
  Iterable<(int, HugeHit)> _hitsOn(int line) sync* {
    var lo = 0, hi = _hits.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_hits[mid].line < line) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    for (var i = lo; i < _hits.length && _hits[i].line == line; i++) {
      yield (i, _hits[i]);
    }
  }

  @override
  void didUpdateWidget(HugeTextView old) {
    super.didUpdateWidget(old);
    if (!identical(old.file, widget.file)) {
      old.file.removeListener(_restart);
      widget.file.addListener(_restart);
    }
    if (old.path != widget.path || old.modified != widget.modified || old.length != widget.length) _restart();
  }

  @override
  void dispose() {
    widget.file.removeListener(_restart);
    _stop();
    _scroll.dispose();
    _horizontal.dispose();
    _focus.dispose();
    _goTo.dispose();
    _goToFocus.dispose();
    _find.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  void _reveal(int line) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final top = line * _rowHeight;
    if (top < p.pixels || top + _rowHeight > p.pixels + p.viewportDimension) {
      _scroll.jumpTo((top - p.viewportDimension / 3).clamp(0, p.maxScrollExtent));
    }
  }

  void _goToLine() {
    final l10n = AppLocalizations.of(context);
    final n = int.tryParse(_goTo.text.trim().replaceAll(',', ''));
    if (n == null || n < 1 || n > _index.lines) {
      setState(() => _message = _index.done ? l10n.hugeBadLine(_index.lines) : l10n.hugeLineNotYet);
      return;
    }
    setState(() {
      _message = null;
      _anchor = _selected = n - 1;
    });
    _reveal(n - 1);
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final mod = Platform.isMacOS ? keys.isMetaPressed : keys.isControlPressed;
    final k = event.logicalKey;
    if (mod && k == LogicalKeyboardKey.keyF) {
      _findFocus.requestFocus();
      _find.selection = TextSelection(baseOffset: 0, extentOffset: _find.text.length);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.f3) {
      _next(keys.isShiftPressed ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (keys.isControlPressed && k == LogicalKeyboardKey.keyG) {
      _goToFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (mod && k == LogicalKeyboardKey.keyC) {
      unawaited(_copy());
      return KeyEventResult.handled;
    }
    final page = _scroll.hasClients ? (_scroll.position.viewportDimension / _rowHeight).floor() : 20;
    final current = _selected ?? 0;
    final next = switch (k) {
      LogicalKeyboardKey.arrowUp => current - 1,
      LogicalKeyboardKey.arrowDown => current + 1,
      LogicalKeyboardKey.pageUp => current - page,
      LogicalKeyboardKey.pageDown => current + page,
      LogicalKeyboardKey.home when mod => 0,
      LogicalKeyboardKey.end when mod => _index.lines - 1,
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    final line = next.clamp(0, _index.lines - 1);
    setState(() {
      _selected = line;
      if (!keys.isShiftPressed) _anchor = line;
    });
    _reveal(line);
    return KeyEventResult.handled;
  }

  /// 고른 줄을 복사한다. 너무 많으면(1만 줄) 앞의 것만, 아직 읽지 않은 줄은 뺀다.
  Future<void> _copy() async {
    final a = _anchor, b = _selected;
    if (a == null || b == null) return;
    final from = a < b ? a : b, to = a < b ? b : a;
    final last = to - from >= 10000 ? from + 9999 : to;
    final lines = [for (var i = from; i <= last; i++) ?_source.line(i)];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _message = l10n.hugeCopied(lines.length));
  }

  /// 줄 글에 찾은 곳을 칠한다.
  InlineSpan _spans(String text, int line, TextStyle style, Color mark, Color markCurrent) {
    if (_hits.isEmpty) return TextSpan(text: text, style: style);
    final children = <InlineSpan>[];
    var at = 0;
    for (final (index, hit) in _hitsOn(line)) {
      if (hit.column >= text.length) break;
      if (hit.column < at) continue;
      final end = (hit.column + hit.length).clamp(0, text.length);
      children
        ..add(TextSpan(text: text.substring(at, hit.column)))
        ..add(
          TextSpan(
            text: text.substring(hit.column, end),
            style: TextStyle(backgroundColor: index == _current ? markCurrent : mark),
          ),
        );
      at = end;
    }
    if (children.isEmpty) return TextSpan(text: text, style: style);
    children.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: children);
  }

  Widget _findBar(AppLocalizations l10n, ThemeData theme) {
    final scheme = theme.colorScheme;
    Widget toggle(String label, String tooltip, bool value, ValueChanged<bool> onChanged, Key key) => Tooltip(
      message: tooltip,
      child: FilterChip(
        key: key,
        label: Text(label),
        selected: value,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (v) {
          onChanged(v);
          if (_searched != null) unawaited(_search());
        },
      ),
    );
    final String? status;
    if (_findError != null) {
      status = _findError;
    } else if (_searched == null) {
      status = null;
    } else if (_searching) {
      status = l10n.hugeSearching(_hits.length, (_scanned * 100 / (widget.length == 0 ? 1 : widget.length)).floor());
    } else if (_hits.isEmpty) {
      status = l10n.hugeNoMatches;
    } else {
      status = [
        if (_current >= 0) '${_current + 1}/${_hits.length}' else l10n.hugeMatches(_hits.length),
        if (_truncated) l10n.hugeTruncated,
      ].join('  ');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter, shift: true): () => _next(-1),
                const SingleActivator(LogicalKeyboardKey.f3): () => _next(1),
                const SingleActivator(LogicalKeyboardKey.f3, shift: true): () => _next(-1),
                const SingleActivator(LogicalKeyboardKey.escape): () => _focus.requestFocus(),
              },
              child: TextField(
                key: const ValueKey('huge-find'),
                controller: _find,
                focusNode: _findFocus,
                style: theme.textTheme.bodySmall,
                decoration: InputDecoration(
                  hintText: l10n.hugeFindHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
                ),
                onSubmitted: (_) {
                  _next(1);
                  _findFocus.requestFocus();
                },
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          toggle(
            'Aa',
            l10n.findMatchCase,
            _caseSensitive,
            (v) => setState(() => _caseSensitive = v),
            const ValueKey('huge-case'),
          ),
          toggle(
            'ab',
            l10n.folderSearchWholeWord,
            _wholeWord,
            (v) => setState(() => _wholeWord = v),
            const ValueKey('huge-word'),
          ),
          toggle('.*', l10n.findRegex, _regex, (v) => setState(() => _regex = v), const ValueKey('huge-regex')),
          IconButton(
            key: const ValueKey('huge-previous'),
            tooltip: '${l10n.hugeFindPrevious} (⇧F3)',
            icon: const AppIcon(AppIcons.arrowUp),
            onPressed: () => _next(-1),
          ),
          IconButton(
            key: const ValueKey('huge-next'),
            tooltip: '${l10n.hugeFindNext} (F3)',
            icon: const AppIcon(AppIcons.arrowDown),
            onPressed: () => _next(1),
          ),
          if (status != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                status,
                key: const ValueKey('huge-find-status'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: _findError != null ? scheme.error : null),
              ),
            ),
        ],
      ),
    );
  }

  static String _size(int bytes) => bytes < 1024 * 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';

  static String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
    _rowHeight = measure.height.ceilToDouble() + 2;
    measure.dispose();
    final lines = _index.lines;
    final numberWidth = charWidth * (_thousands(lines).length + 1) + AppSpacing.md;
    final muted = style.copyWith(color: scheme.onSurfaceVariant);
    final mark = scheme.tertiary.withValues(alpha: 0.3);
    final markCurrent = scheme.tertiary.withValues(alpha: 0.65);
    final a = _anchor, b = _selected;
    final from = a == null || b == null ? -1 : (a < b ? a : b);
    final to = a == null || b == null ? -2 : (a < b ? b : a);

    Widget row(BuildContext context, int i) {
      final text = _source.line(i);
      if (text != null && text.length > _longest) {
        // 보인 줄 가운데 가장 긴 것만큼 옆으로 밀 수 있게 (2천 자까지).
        final grow = text.length.clamp(0, 2000);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && grow > _longest) setState(() => _longest = grow);
        });
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _focus.requestFocus();
          setState(() {
            _selected = i;
            if (!HardwareKeyboard.instance.isShiftPressed || _anchor == null) _anchor = i;
          });
        },
        child: Container(
          color: i >= from && i <= to ? scheme.primary.withValues(alpha: 0.18) : null,
          child: Row(
            children: [
              SizedBox(
                width: numberWidth,
                child: Text('${i + 1}', style: muted, textAlign: TextAlign.right),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text.rich(
                  _spans(text ?? '', i, style, mark, markCurrent),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final status = [
      if (_index.done)
        l10n.hugeLines(_thousands(lines))
      else
        l10n.hugeIndexing((_index.indexedBytes * 100 / (widget.length == 0 ? 1 : widget.length)).floor()),
      _size(widget.length),
      widget.file.encoding.label,
      l10n.readOnlyTooLargeShort,
    ].join('  ·  ');

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: ColoredBox(
        color: scheme.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 220,
                    child: TextField(
                      key: const ValueKey('huge-goto'),
                      controller: _goTo,
                      focusNode: _goToFocus,
                      style: theme.textTheme.bodySmall,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: l10n.hugeGoToHint,
                        isDense: true,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
                      ),
                      onSubmitted: (_) => _goToLine(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  PopupMenuButton<TextEncoding>(
                    key: const ValueKey('huge-encoding'),
                    tooltip: l10n.hugeEncodingTooltip,
                    onSelected: (e) => widget.file.encoding = e,
                    itemBuilder: (context) => [
                      for (final e in TextEncoding.values) PopupMenuItem(value: e, height: 32, child: Text(e.label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      child: Text(
                        widget.file.confident ? widget.file.encoding.label : '${widget.file.encoding.label} ?',
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.primary),
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_message case final m?)
                    Text(
                      m,
                      key: const ValueKey('huge-message'),
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.tertiary),
                    ),
                ],
              ),
            ),
            _findBar(l10n, theme),
            const Divider(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wanted = numberWidth + AppSpacing.md * 2 + charWidth * (_longest + 2);
                  final width = wanted > constraints.maxWidth ? wanted : constraints.maxWidth;
                  return Scrollbar(
                    controller: _horizontal,
                    child: SingleChildScrollView(
                      controller: _horizontal,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width,
                        height: constraints.maxHeight,
                        child: Scrollbar(
                          controller: _scroll,
                          child: ListView.builder(
                            key: const ValueKey('huge-rows'),
                            controller: _scroll,
                            itemExtent: _rowHeight,
                            itemCount: lines,
                            padding: const EdgeInsets.only(right: AppSpacing.md),
                            itemBuilder: row,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
              child: Text(status, key: const ValueKey('huge-status'), style: theme.textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}
