// 초대형 글 보기 (FEATURES.md W-09). 50 MB 넘는 글 파일을 읽기 전용으로: 줄 번호와 글, 한 줄씩 (줄 바꿈 없음).
// 줄 색인은 다른 isolate 에서 하고 (huge_text.dart), 색인하는 동안 센 줄까지 보이고 스크롤이 늘어난다.
// 줄을 누르면 고르고 Shift+누르기로 늘린다. ⌘C·Ctrl+C 는 고른 줄 가운데 읽어 둔 것을 복사한다.
// 위 칸: 줄로 가기(⌃G 가 이 칸으로), 인코딩 바꾸기(앞부분만 보고 정했으므로). 찾기는 M4 2단계(Q-07).

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/document/huge_text.dart';
import '../core/document/text_format.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../editor/huge_file.dart';
import '../l10n/app_localizations.dart';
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
    unawaited(_source.close());
  }

  void _restart() {
    _stop();
    setState(_start);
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
                child: Text(text ?? '', style: style, maxLines: 1, softWrap: false, overflow: TextOverflow.clip),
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
