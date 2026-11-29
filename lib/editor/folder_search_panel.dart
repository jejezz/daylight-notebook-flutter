// 폴더에서 찾기 패널 (FEATURES.md Q-06, Q-04 의 결과 목록). 편집 영역과 상태 줄 사이에 열린다 (UI_UX.md "폴더에서 찾기").
//
// - 검색은 lib/core/search/folder_search.dart (다른 isolate). 결과는 파일마다 바로 오고, 화면은 50 ms 에 한 번만 다시 그린다.
// - 결과 줄을 누르면 그 파일을 열고 일치를 선택한다 ([FolderSearchPanel.onOpen]).
// - 검색어·옵션·폴더·규칙·결과는 패널을 닫아도 [FolderSearchController] 에 남는다.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/search/folder_search.dart';
import '../core/search/glob.dart';
import '../core/search/search_query.dart';
import '../core/search/text_search.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class FolderSearchController extends ChangeNotifier {
  FolderSearchController() {
    exclude.text = defaultExcludes;
  }

  final query = TextEditingController();
  final folder = TextEditingController();
  final include = TextEditingController();
  final exclude = TextEditingController();
  final queryFocus = FocusNode(debugLabel: 'folder-search');

  bool caseSensitive = false;
  bool regex = false;
  bool wholeWord = false;

  final List<FileHits> files = [];
  SearchProgress? progress;
  SearchDone? done;

  /// 접은 파일 경로.
  final Set<String> collapsed = {};

  FolderSearch? _search;
  StreamSubscription<FolderSearchEvent>? _subscription;
  Timer? _redraw;
  List<_Row>? _rows;

  bool get running => _search != null && !_search!.finished;

  SearchQuery get currentQuery =>
      SearchQuery(query.text, caseSensitive: caseSensitive, regex: regex, wholeWord: wholeWord);

  /// 폴더 칸이 비어 있으면 [fallbackFolder] 로 채운다 (지금 문서의 폴더).
  void prefill({String? fallbackFolder, String? selection}) {
    if (folder.text.isEmpty && fallbackFolder != null) folder.text = fallbackFolder;
    if (selection != null && selection.isNotEmpty && !selection.contains('\n')) query.text = selection;
    query.selection = TextSelection(baseOffset: 0, extentOffset: query.text.length);
  }

  void toggle({bool? caseSensitive, bool? regex, bool? wholeWord}) {
    this.caseSensitive = caseSensitive ?? this.caseSensitive;
    this.regex = regex ?? this.regex;
    this.wholeWord = wholeWord ?? this.wholeWord;
    notifyListeners();
  }

  /// 새로 찾는다. 하던 검색은 멈춘다. 찾을 말이나 폴더가 비어 있으면 아무것도 하지 않는다.
  void start() {
    final q = currentQuery;
    if (q.isEmpty || folder.text.trim().isEmpty) return;
    _stop();
    files.clear();
    collapsed.clear();
    progress = null;
    done = null;
    _rows = null;
    final search = FolderSearch.start(
      q,
      FolderSearchOptions(root: folder.text.trim(), include: include.text, exclude: exclude.text),
    );
    _search = search;
    _subscription = search.events.listen((e) {
      switch (e) {
        case FileHits():
          files.add(e);
          _rows = null;
        case SearchProgress():
          progress = e;
        case SearchDone():
          done = e;
      }
      if (e is SearchDone) {
        _redraw?.cancel();
        _redraw = null;
        notifyListeners();
      } else {
        _redraw ??= Timer(const Duration(milliseconds: 50), () {
          _redraw = null;
          notifyListeners();
        });
      }
    });
    notifyListeners();
  }

  void cancel() {
    _search?.cancel();
    notifyListeners();
  }

  void toggleFile(String path) {
    collapsed.contains(path) ? collapsed.remove(path) : collapsed.add(path);
    _rows = null;
    notifyListeners();
  }

  void setAllCollapsed(bool value) {
    collapsed.clear();
    if (value) collapsed.addAll(files.map((f) => f.path));
    _rows = null;
    notifyListeners();
  }

  int get matchCount => files.fold(0, (n, f) => n + f.matches);

  List<_Row> get _flat => _rows ??= [
    for (final f in files) ...[
      _Row(f, null),
      if (!collapsed.contains(f.path))
        for (final h in f.hits) _Row(f, h),
    ],
  ];

  void _stop() {
    _search?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    _search = null;
    _redraw?.cancel();
    _redraw = null;
  }

  @override
  void dispose() {
    _stop();
    query.dispose();
    folder.dispose();
    include.dispose();
    exclude.dispose();
    queryFocus.dispose();
    super.dispose();
  }
}

/// 목록의 한 줄: 파일 머리([hit] 가 null) 또는 일치 줄.
class _Row {
  const _Row(this.file, this.hit);

  final FileHits file;
  final LineHit? hit;
}

class FolderSearchPanel extends StatefulWidget {
  const FolderSearchPanel({
    super.key,
    required this.controller,
    required this.onOpen,
    required this.onClose,
    required this.onPickFolder,
  });

  final FolderSearchController controller;

  /// 결과 줄을 눌렀다: 그 파일의 [line] 줄(0부터) [column] 열에서 [length] 글자를 선택해 연다.
  final void Function(String path, int line, int column, int length) onOpen;
  final VoidCallback onClose;

  /// 폴더 고르기 대화상자. 고른 경로를 돌려준다.
  final Future<String?> Function() onPickFolder;

  @override
  State<FolderSearchPanel> createState() => _FolderSearchPanelState();
}

class _FolderSearchPanelState extends State<FolderSearchPanel> {
  /// 패널 높이. 위쪽 가장자리를 끌어 바꾼다.
  double _height = 300;

  FolderSearchController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.onClose},
        child: Material(
          color: scheme.surfaceContainerLow,
          child: SizedBox(
            height: _height,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ResizeHandle(onDrag: (dy) => setState(() => _height = (_height - dy).clamp(160, 800))),
                _header(l10n, theme),
                _queryRow(l10n),
                _filterRow(l10n),
                _status(l10n, theme),
                const Divider(height: 1),
                Expanded(child: _results(theme)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l10n, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
    child: Row(
      children: [
        Text(l10n.folderSearchTitle, style: theme.textTheme.titleSmall),
        const Spacer(),
        if (c.files.isNotEmpty) ...[
          _iconButton(AppIcons.caretRight, l10n.folderSearchCollapseAll, () => c.setAllCollapsed(true)),
          _iconButton(AppIcons.caretDown, l10n.folderSearchExpandAll, () => c.setAllCollapsed(false)),
        ],
        _iconButton(AppIcons.x, l10n.folderSearchClose, widget.onClose, key: const ValueKey('folder-search-close')),
      ],
    ),
  );

  Widget _queryRow(AppLocalizations l10n) {
    final error = c.currentQuery.error;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('folder-search-query'),
              controller: c.query,
              focusNode: c.queryFocus,
              autofocus: true,
              decoration: InputDecoration(hintText: l10n.findHint, isDense: true, errorText: error),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => c.start(),
            ),
          ),
          _toggle(
            AppIcons.textAa,
            l10n.findMatchCase,
            c.caseSensitive,
            () => c.toggle(caseSensitive: !c.caseSensitive),
          ),
          _toggle(
            AppIcons.textUnderline,
            l10n.folderSearchWholeWord,
            c.wholeWord,
            () => c.toggle(wholeWord: !c.wholeWord),
          ),
          _toggle(AppIcons.code, l10n.findRegex, c.regex, () => c.toggle(regex: !c.regex)),
          const SizedBox(width: AppSpacing.xs),
          if (c.running)
            _iconButton(AppIcons.stop, l10n.folderSearchStop, c.cancel, key: const ValueKey('folder-search-stop'))
          else
            _iconButton(
              AppIcons.magnifyingGlass,
              l10n.folderSearchStart,
              error == null ? c.start : null,
              key: const ValueKey('folder-search-start'),
            ),
        ],
      ),
    );
  }

  Widget _filterRow(AppLocalizations l10n) {
    Widget field(TextEditingController controller, String hint, {Key? key, int flex = 1}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: TextField(
          key: key,
          controller: controller,
          decoration: InputDecoration(hintText: hint, isDense: true),
          onSubmitted: (_) => c.start(),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
      child: Row(
        children: [
          field(c.folder, l10n.folderSearchFolderHint, key: const ValueKey('folder-search-folder'), flex: 3),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: _iconButton(AppIcons.folderSimple, l10n.folderSearchPickFolder, () async {
              final picked = await widget.onPickFolder();
              if (picked != null) c.folder.text = picked;
            }),
          ),
          field(c.include, l10n.folderSearchIncludeHint, flex: 2),
          field(c.exclude, l10n.folderSearchExcludeHint, flex: 2),
        ],
      ),
    );
  }

  Widget _status(AppLocalizations l10n, ThemeData theme) {
    final done = c.done;
    final style = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final errorStyle = style?.copyWith(color: theme.colorScheme.error);
    final parts = <(String, TextStyle?)>[];
    if (c.folder.text.trim().isEmpty) {
      parts.add((l10n.folderSearchNoFolder, style));
    } else if (done?.error case final error?) {
      parts.add((error, errorStyle));
    } else if (done != null) {
      parts.add((
        done.matches == 0 && !done.cancelled
            ? l10n.findNoResults
            : l10n.folderSearchSummary(
                done.matches,
                done.matchedFiles,
                done.scanned,
                (done.elapsed.inMilliseconds / 1000).toStringAsFixed(1),
              ),
        done.matches == 0 && !done.cancelled ? errorStyle : style,
      ));
      if (done.cancelled) parts.add((l10n.folderSearchCancelled, style));
      if (done.limitReached) parts.add((l10n.folderSearchLimit(done.matches), errorStyle));
      if (done.skippedBinary + done.skippedLarge + done.unreadable > 0) {
        parts.add((l10n.folderSearchSkipped(done.skippedBinary, done.skippedLarge, done.unreadable), style));
      }
    } else if (c.running) {
      parts.add((l10n.folderSearchSearching(c.progress?.scanned ?? 0), style));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xs),
      child: Text.rich(
        key: const ValueKey('folder-search-status'),
        TextSpan(
          children: [
            for (final (i, (text, s)) in parts.indexed) TextSpan(text: i == 0 ? text : '  ·  $text', style: s),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _results(ThemeData theme) {
    final rows = c._flat;
    final scheme = theme.colorScheme;
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Consolas'],
    );
    final highlight = scheme.tertiaryContainer;
    return ListView.builder(
      itemCount: rows.length,
      itemExtent: 24,
      itemBuilder: (context, i) {
        final row = rows[i];
        final hit = row.hit;
        if (hit == null) {
          final f = row.file;
          final slash = f.relative.lastIndexOf('/');
          final open = !c.collapsed.contains(f.path);
          return InkWell(
            onTap: () => c.toggleFile(f.path),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  AppIcon(open ? AppIcons.caretDown : AppIcons.caretRight, size: 14),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: f.relative.substring(slash + 1),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (slash > 0)
                            TextSpan(
                              text: '  ${f.relative.substring(0, slash)}',
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text('${f.matches}', style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          );
        }
        final first = hit.spans.first;
        return InkWell(
          onTap: () => widget.onOpen(row.file.path, hit.line, first.$1, first.$2),
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xl + AppSpacing.sm, right: AppSpacing.sm),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    '${hit.line + 1}',
                    textAlign: TextAlign.right,
                    style: mono?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text.rich(_preview(hit, mono, highlight), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 미리보기 글에 일치를 칠한다. 앞 공백은 걷어 낸다.
  static TextSpan _preview(LineHit hit, TextStyle? style, Color highlight) {
    final text = hit.preview;
    var lead = 0;
    while (lead < text.length && (text[lead] == ' ' || text[lead] == '\t')) {
      lead++;
    }
    final spans = <TextSpan>[];
    var at = lead;
    for (final (start, length) in hit.spans) {
      final s = (start - hit.previewStart).clamp(lead, text.length);
      final e = (start - hit.previewStart + length).clamp(s, text.length);
      if (s < at) continue;
      if (s > at) spans.add(TextSpan(text: text.substring(at, s)));
      spans.add(
        TextSpan(
          text: text.substring(s, e),
          style: TextStyle(backgroundColor: highlight),
        ),
      );
      at = e;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: spans);
  }

  Widget _toggle(DuotoneIcon icon, String tooltip, bool on, VoidCallback onTap) => IconButton(
    tooltip: tooltip,
    isSelected: on,
    iconSize: 18,
    visualDensity: VisualDensity.compact,
    icon: AppIcon(icon),
    onPressed: onTap,
  );

  Widget _iconButton(DuotoneIcon icon, String tooltip, VoidCallback? onTap, {Key? key}) => IconButton(
    key: key,
    tooltip: tooltip,
    iconSize: 18,
    visualDensity: VisualDensity.compact,
    icon: AppIcon(icon),
    onPressed: onTap,
  );
}

/// 패널 위쪽 가장자리: 끌어서 높이를 바꾼다.
class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeRow,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (d) => onDrag(d.delta.dy),
      child: Container(height: 5, color: Theme.of(context).dividerColor.withValues(alpha: 0.4)),
    ),
  );
}
