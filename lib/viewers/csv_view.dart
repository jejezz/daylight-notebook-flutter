// CSV·TSV 표 보기 (FEATURES.md W-05). 구분자는 감지하고 바꿀 수 있다. 머리글 줄은 늘 위에, 행 번호(와 고르면 첫 열)는
// 늘 왼쪽에 남는다. 머리글을 누르면 그 열로 오름차순 → 내림차순 → 원래 순서. 칸을 누르면 아래에 전체 값.
// 줄은 높이가 같아 행이 많아도 보이는 것만 그린다. 큰 글(512 KB 초과)은 다른 isolate 에서 나눈다.
// 표 보기는 원문을 바꾸지 않는다 — 고치기는 편집기에서 (나란히 보면 고치는 대로 다시 그린다).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/text/csv.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class CsvView extends StatefulWidget {
  const CsvView({super.key, required this.text, this.preferTab = false, this.scroll});

  final String text;

  /// `.tsv` 파일: 탭을 먼저 본다.
  final bool preferTab;

  /// 나란히 볼 때 편집기와 맞추는 세로 스크롤.
  final ScrollController? scroll;

  static const _isolateChars = 512 * 1024;

  @override
  State<CsvView> createState() => _CsvViewState();
}

typedef _Parse = ({String text, String delimiter});

CsvTable _parse(_Parse p) => parseCsv(p.text, delimiter: p.delimiter);

class _CsvViewState extends State<CsvView> {
  CsvTable? _table;
  String? _chosenDelimiter;
  bool _header = true;
  bool _freeze = false;
  int? _sortColumn;
  bool _ascending = true;
  List<int>? _order;
  (int, int)? _selected; // (행 = _rows 안의 자리, 열)
  int _parseToken = 0;

  ScrollController? _ownRight;
  ScrollController get _right => widget.scroll ?? (_ownRight ??= ScrollController());
  final _left = ScrollController();
  final _horizontal = ScrollController();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _left.addListener(() => _sync(_left, _right));
    _right.addListener(_fromRight);
    unawaited(_reparse());
  }

  void _fromRight() => _sync(_right, _left);

  void _sync(ScrollController from, ScrollController to) {
    if (_syncing || !from.hasClients || !to.hasClients) return;
    final target = from.positions.last.pixels.clamp(0.0, to.position.maxScrollExtent);
    if ((target - to.position.pixels).abs() < 0.5) return;
    _syncing = true;
    to.jumpTo(target);
    _syncing = false;
  }

  @override
  void didUpdateWidget(CsvView old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      (old.scroll ?? _ownRight)?.removeListener(_fromRight);
      _right.addListener(_fromRight);
    }
    if (old.text != widget.text) unawaited(_reparse());
  }

  @override
  void dispose() {
    _right.removeListener(_fromRight);
    _ownRight?.dispose();
    _left.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  String get _delimiter => _chosenDelimiter ?? detectDelimiter(widget.text, preferTab: widget.preferTab);

  Future<void> _reparse() async {
    final token = ++_parseToken;
    final input = (text: widget.text, delimiter: _delimiter);
    final table = widget.text.length > CsvView._isolateChars ? await compute(_parse, input) : _parse(input);
    if (!mounted || token != _parseToken) return;
    setState(() {
      _table = table;
      _order = null;
      _sortOrder();
    });
  }

  /// 머리글을 뺀 데이터 행의 자리들.
  List<List<String>> get _rows {
    final rows = _table?.rows ?? const <List<String>>[];
    return _header && rows.isNotEmpty ? rows.sublist(1) : rows;
  }

  void _sortOrder() {
    final rows = _rows;
    final column = _sortColumn;
    if (column == null) {
      _order = null;
      return;
    }
    String at(int i) => column < rows[i].length ? rows[i][column] : '';
    final order = List<int>.generate(rows.length, (i) => i);
    // 같은 값은 원래 차례 (안정 정렬: mergeSort 대신 자리로 비교를 끝낸다).
    order.sort((a, b) {
      final c = compareCells(at(a), at(b));
      return c != 0 ? (_ascending ? c : -c) : a.compareTo(b);
    });
    _order = order;
  }

  void _toggleSort(int column) {
    setState(() {
      if (_sortColumn != column) {
        _sortColumn = column;
        _ascending = true;
      } else if (_ascending) {
        _ascending = false;
      } else {
        _sortColumn = null;
      }
      _sortOrder();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final table = _table;
    if (table == null) return const SizedBox.expand();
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
    final rowHeight = measure.height.ceilToDouble() + 8;
    measure.dispose();

    final rows = _rows;
    final headerRow = _header && table.rows.isNotEmpty ? table.rows.first : null;
    final columns = table.columnCount;
    // 열 폭: 머리글과 앞 200행에서 가장 긴 것, 3–40자.
    final widths = List<double>.generate(columns, (c) {
      var longest = headerRow != null && c < headerRow.length ? headerRow[c].length + 2 : 3;
      for (var i = 0; i < rows.length && i < 200; i++) {
        if (c < rows[i].length && rows[i][c].length > longest) longest = rows[i][c].length;
      }
      return charWidth * longest.clamp(3, 40) + AppSpacing.md * 2;
    });
    final numberWidth = charWidth * ('${rows.length}'.length + 1).clamp(3, 12) + AppSpacing.md * 2;
    final frozen = _freeze && columns > 0 ? 1 : 0;
    final border = BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6), width: 0.5);
    final headerStyle = style.copyWith(fontWeight: FontWeight.w600);
    final numberStyle = style.copyWith(color: scheme.onSurfaceVariant);
    final order = _order;

    Widget cell(
      String text,
      double width,
      TextStyle textStyle, {
      bool selected = false,
      VoidCallback? onTap,
      Color? color,
    }) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: width,
        height: rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: selected ? scheme.primary.withValues(alpha: 0.2) : color,
          border: Border(right: border, bottom: border),
        ),
        child: Text(text, style: textStyle, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
      ),
    );

    Widget headerCell(int c) {
      final name = headerRow != null && c < headerRow.length ? headerRow[c] : _columnName(c);
      final sorted = _sortColumn == c;
      return GestureDetector(
        key: ValueKey('csv-header-$c'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggleSort(c),
        child: Container(
          width: widths[c],
          height: rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            border: Border(right: border, bottom: border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(name, style: headerStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (sorted) AppIcon(_ascending ? AppIcons.arrowUp : AppIcons.arrowDown, size: 12),
            ],
          ),
        ),
      );
    }

    Widget dataRow(int view, List<int> cols) {
      final index = order == null ? view : order[view];
      final row = rows[index];
      final shade = view.isOdd ? scheme.surfaceContainerLowest : null;
      return Row(
        children: [
          for (final c in cols)
            if (c < 0)
              cell('${index + 1}', numberWidth, numberStyle, color: scheme.surfaceContainerLow)
            else
              cell(
                c < row.length ? row[c] : '',
                widths[c],
                style,
                color: shade,
                selected: _selected == (view, c),
                onTap: () => setState(() => _selected = (view, c)),
              ),
        ],
      );
    }

    Widget part(List<int> cols, ScrollController controller, {Key? key}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final c in cols)
              if (c < 0)
                Container(
                  width: numberWidth,
                  height: rowHeight,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    border: Border(right: border, bottom: border),
                  ),
                )
              else
                headerCell(c),
          ],
        ),
        Expanded(
          child: SizedBox(
            width: cols.fold<double>(0, (w, c) => w + (c < 0 ? numberWidth : widths[c])),
            child: ListView.builder(
              key: key,
              controller: controller,
              itemExtent: rowHeight,
              itemCount: rows.length,
              itemBuilder: (_, i) => dataRow(i, cols),
            ),
          ),
        ),
      ],
    );

    final leftCols = [-1, for (var c = 0; c < frozen; c++) c];
    final rightCols = [for (var c = frozen; c < columns; c++) c];
    final selected = _selected;
    String? selectedText;
    if (selected != null && selected.$1 < rows.length) {
      final index = order == null ? selected.$1 : order[selected.$1];
      final row = rows[index];
      final value = selected.$2 < row.length ? row[selected.$2] : '';
      selectedText = '${l10n.csvCell(index + 1, selected.$2 + 1)}: $value';
    }

    return ColoredBox(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.csvDelimiter, style: theme.textTheme.bodySmall),
                SegmentedButton<String>(
                  key: const ValueKey('csv-delimiter'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [
                    for (final d in csvDelimiters) ButtonSegment(value: d, label: Text(d == '\t' ? l10n.csvTab : d)),
                  ],
                  selected: {table.delimiter},
                  onSelectionChanged: (s) {
                    _chosenDelimiter = s.first;
                    unawaited(_reparse());
                  },
                ),
                FilterChip(
                  key: const ValueKey('csv-header-toggle'),
                  label: Text(l10n.csvHeader),
                  selected: _header,
                  showCheckmark: false,
                  onSelected: (v) => setState(() {
                    _header = v;
                    _selected = null;
                    _sortOrder();
                  }),
                ),
                FilterChip(
                  key: const ValueKey('csv-freeze'),
                  label: Text(l10n.csvFreeze),
                  selected: _freeze,
                  showCheckmark: false,
                  onSelected: (v) => setState(() => _freeze = v),
                ),
                Text(
                  l10n.csvSize(rows.length, columns),
                  key: const ValueKey('csv-size'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: rows.isEmpty && headerRow == null
                ? Center(child: Text(l10n.csvEmpty))
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      part(leftCols, _left),
                      Expanded(
                        child: Scrollbar(
                          controller: _horizontal,
                          child: SingleChildScrollView(
                            controller: _horizontal,
                            scrollDirection: Axis.horizontal,
                            child: Scrollbar(
                              controller: _right,
                              child: part(rightCols, _right, key: const ValueKey('csv-rows')),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
            child: Text(
              table.unclosedQuoteRow != null ? l10n.csvUnclosed(table.unclosedQuoteRow! + 1) : selectedText ?? '',
              key: const ValueKey('csv-status'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: table.unclosedQuoteRow != null ? scheme.tertiary : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 머리글이 없을 때 열 이름: A, B, …, Z, AA.
  static String _columnName(int c) {
    var n = c + 1;
    final out = StringBuffer();
    while (n > 0) {
      final r = (n - 1) % 26;
      out.write(String.fromCharCode(0x41 + r));
      n = (n - 1) ~/ 26;
    }
    return out.toString().split('').reversed.join();
  }
}
