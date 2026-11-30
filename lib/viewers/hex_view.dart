// Hex 보기 (FEATURES.md W-04): 바이너리 파일을 읽기 전용으로, 한 줄에 16바이트 — 오프셋 · 16진수 · 글자.
// 파일 전체를 읽지 않는다 (hex_source.dart): 1 GB 파일도 보이는 줄의 쪽만 읽는다. 줄 높이가 같아 ListView 가
// 줄 수만큼의 자리를 계산 없이 잡는다 (1 GB = 6,700만 줄).
//
// 바이트를 누르거나 화살표·Page Up/Down·Home/End 로 고른다. 위쪽 칸에서 오프셋으로 가기(⌃G 가 그 칸으로),
// 바이트(4D 5A) 또는 글로 찾기(⌘F·Ctrl+F 가 그 칸으로) — 찾기는 다른 isolate 에서 지금 위치 다음부터 돌아서 찾는다.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/document/hex_source.dart';
import '../editor/editor_fonts.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class HexView extends StatefulWidget {
  const HexView({super.key, required this.path, required this.length, this.modified});

  final String path;
  final int length;

  /// 디스크의 시각. 바뀌면 다시 읽는다.
  final DateTime? modified;

  static const bytesPerRow = 16;

  @override
  State<HexView> createState() => _HexViewState();
}

class _HexViewState extends State<HexView> {
  late HexSource _source = _open();
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'hex');
  final _goTo = TextEditingController();
  final _find = TextEditingController();
  final _findFocus = FocusNode(debugLabel: 'hex-find');
  final _goToFocus = FocusNode(debugLabel: 'hex-goto');

  int _selected = 0;
  int _selectedLength = 1;
  bool _hexPattern = true;
  bool _searching = false;
  String? _message;

  int get _rows => (widget.length + HexView.bytesPerRow - 1) ~/ HexView.bytesPerRow;

  final _horizontal = ScrollController();

  @override
  void initState() {
    super.initState();
    // 열자마자 화살표로 움직이게 (편집기가 없어 다른 곳에 포커스가 남아 있을 수 있다).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  HexSource _open() => HexSource(widget.path)..onLoaded = () => mounted ? setState(() {}) : null;

  @override
  void didUpdateWidget(HexView old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      unawaited(_source.close());
      _source = _open();
    } else if (old.modified != widget.modified || old.length != widget.length) {
      _source.invalidate();
    }
    if (_selected >= widget.length) _select(widget.length == 0 ? 0 : widget.length - 1);
  }

  @override
  void dispose() {
    unawaited(_source.close());
    _scroll.dispose();
    _horizontal.dispose();
    _focus.dispose();
    _goTo.dispose();
    _find.dispose();
    _findFocus.dispose();
    _goToFocus.dispose();
    super.dispose();
  }

  void _select(int offset, {int length = 1, bool reveal = true}) {
    if (widget.length == 0) return;
    setState(() {
      _selected = offset.clamp(0, widget.length - 1);
      _selectedLength = length;
    });
    if (reveal) _reveal();
  }

  double _rowHeight = 20;

  void _reveal() {
    if (!_scroll.hasClients) return;
    final h = _rowHeight;
    final position = _scroll.position;
    final top = (_selected ~/ HexView.bytesPerRow) * h;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (top + h > position.pixels + position.viewportDimension) {
      _scroll.jumpTo((top + h - position.viewportDimension).clamp(0, position.maxScrollExtent));
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final mod = defaultTargetPlatform == TargetPlatform.macOS ? keys.isMetaPressed : keys.isControlPressed;
    final k = event.logicalKey;
    if (mod && k == LogicalKeyboardKey.keyF) {
      _findFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (keys.isControlPressed && k == LogicalKeyboardKey.keyG) {
      _goToFocus.requestFocus();
      return KeyEventResult.handled;
    }
    const row = HexView.bytesPerRow;
    final page = _scroll.hasClients ? (_scroll.position.viewportDimension / _rowHeight).floor() * row : row * 16;
    final next = switch (k) {
      LogicalKeyboardKey.arrowLeft => _selected - 1,
      LogicalKeyboardKey.arrowRight => _selected + 1,
      LogicalKeyboardKey.arrowUp => _selected - row,
      LogicalKeyboardKey.arrowDown => _selected + row,
      LogicalKeyboardKey.pageUp => _selected - page,
      LogicalKeyboardKey.pageDown => _selected + page,
      LogicalKeyboardKey.home => mod ? 0 : _selected - _selected % row,
      LogicalKeyboardKey.end => mod ? widget.length - 1 : _selected - _selected % row + row - 1,
      _ => null,
    };
    if (next == null) return KeyEventResult.ignored;
    _select(next);
    return KeyEventResult.handled;
  }

  void _goToOffset() {
    final l10n = AppLocalizations.of(context);
    final offset = parseOffset(_goTo.text);
    if (offset == null || offset < 0 || offset >= widget.length) {
      setState(() => _message = l10n.hexBadOffset);
      return;
    }
    setState(() => _message = null);
    _select(offset);
    _focus.requestFocus();
  }

  Future<void> _findNext() async {
    final l10n = AppLocalizations.of(context);
    final pattern = parsePattern(_find.text, hex: _hexPattern);
    if (pattern == null) {
      setState(() => _message = _hexPattern ? l10n.hexBadPattern : null);
      return;
    }
    setState(() {
      _searching = true;
      _message = l10n.hexSearching;
    });
    final at = await findBytes(widget.path, pattern, _selected + 1);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _message = at < 0 ? l10n.hexNotFound : null;
    });
    if (at >= 0) _select(at, length: pattern.length);
  }

  static String _hex(int value, int digits) => value.toRadixString(16).toUpperCase().padLeft(digits, '0');

  static String _size(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KB'
      : bytes < 1024 * 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';

  static String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = EditorSettingsScope.maybeOf(context);
    // 글자 칸을 맞춰 그리므로 고정폭이 아닌 글꼴을 골랐으면 기본 고정폭 글꼴로.
    final chosen = settings?.font ?? const EditorFont();
    final fixed = isMonospaceStyle(editorTextStyle(1, chosen)) ? chosen : chosen.copyWith(family: () => null);
    final style = editorTextStyle(settings?.zoom ?? 1, fixed).copyWith(color: scheme.onSurface, height: 1.4);
    final measure = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final charWidth = measure.width;
    final rowHeight = measure.height.ceilToDouble() + 2;
    measure.dispose();
    _rowHeight = rowHeight;
    final digits = widget.length > 0xFFFFFFFF ? widget.length.toRadixString(16).length : 8;
    final muted = style.copyWith(color: scheme.onSurfaceVariant);
    final faint = style.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.5));
    final mark = scheme.primary.withValues(alpha: 0.25);

    Widget cell(int offset, String text, double width, TextStyle textStyle) {
      final selected = offset >= _selected && offset < _selected + _selectedLength;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _focus.requestFocus();
          _select(offset, reveal: false);
        },
        child: Container(
          width: width,
          height: rowHeight,
          alignment: Alignment.center,
          color: selected ? mark : null,
          child: Text(text, style: textStyle),
        ),
      );
    }

    Widget row(BuildContext context, int index) {
      final start = index * HexView.bytesPerRow;
      final hexCells = <Widget>[];
      final charCells = <Widget>[];
      for (var j = 0; j < HexView.bytesPerRow; j++) {
        final offset = start + j;
        if (j == 8) hexCells.add(SizedBox(width: charWidth));
        if (offset >= widget.length) {
          hexCells.add(SizedBox(width: charWidth * 3));
          charCells.add(SizedBox(width: charWidth));
          continue;
        }
        final b = _source.byteAt(offset);
        hexCells.add(cell(offset, b == null ? '··' : _hex(b, 2), charWidth * 3, b == null || b == 0 ? faint : style));
        final printable = b != null && b >= 0x20 && b < 0x7F;
        charCells.add(cell(offset, printable ? String.fromCharCode(b) : '.', charWidth, printable ? style : faint));
      }
      return Row(
        children: [
          SizedBox(
            width: charWidth * (digits + 2),
            child: Text(_hex(start, digits), style: muted),
          ),
          ...hexCells,
          SizedBox(width: charWidth * 2),
          ...charCells,
        ],
      );
    }

    final value = widget.length == 0 ? null : _source.byteAt(_selected);
    final info = widget.length == 0
        ? l10n.hexEmpty
        : [
            '${l10n.hexOffset} 0x${_hex(_selected, digits)} (${_thousands(_selected)})',
            if (value != null)
              '0x${_hex(value, 2)} · $value${value >= 0x20 && value < 0x7F ? " · '${String.fromCharCode(value)}'" : ''}',
            if (_selectedLength > 1) l10n.hexSelectedBytes(_selectedLength),
            _size(widget.length),
          ].join('   ');

    InputDecoration field(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
    );

    return ColoredBox(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                SizedBox(
                  width: 200,
                  child: TextField(
                    key: const ValueKey('hex-goto'),
                    controller: _goTo,
                    focusNode: _goToFocus,
                    decoration: field(l10n.hexGoToHint),
                    style: theme.textTheme.bodySmall,
                    onSubmitted: (_) => _goToOffset(),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    key: const ValueKey('hex-find'),
                    controller: _find,
                    focusNode: _findFocus,
                    decoration: field(_hexPattern ? l10n.hexFindHexHint : l10n.hexFindTextHint),
                    style: theme.textTheme.bodySmall,
                    onSubmitted: (_) => _searching ? null : unawaited(_findNext()),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SegmentedButton<bool>(
                  key: const ValueKey('hex-mode'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [
                    ButtonSegment(value: true, label: Text(l10n.hexModeHex)),
                    ButtonSegment(value: false, label: Text(l10n.hexModeText)),
                  ],
                  selected: {_hexPattern},
                  onSelectionChanged: (s) => setState(() => _hexPattern = s.first),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton(
                  key: const ValueKey('hex-find-next'),
                  onPressed: _searching ? null : () => unawaited(_findNext()),
                  child: Text(l10n.hexFindNext),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Focus(
              focusNode: _focus,
              autofocus: true,
              onKeyEvent: _onKey,
              // 한 줄(오프셋 · 16진수 16개 · 글자 16개)이 칸보다 넓으면 옆으로 민다 (나눈 화면, 큰 배율).
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final rowWidth = charWidth * (digits + 2 + 16 * 3 + 1 + 2 + 16) + AppSpacing.md * 2;
                  final width = rowWidth > constraints.maxWidth ? rowWidth : constraints.maxWidth;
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
                            key: const ValueKey('hex-rows'),
                            controller: _scroll,
                            itemExtent: rowHeight,
                            itemCount: _rows,
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                            itemBuilder: row,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(info, key: const ValueKey('hex-info'), style: theme.textTheme.bodySmall),
                ),
                if (_message case final m?)
                  Text(
                    m,
                    key: const ValueKey('hex-message'),
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.tertiary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
