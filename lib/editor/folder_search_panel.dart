// 폴더에서 찾기·바꾸기 패널 (FEATURES.md Q-04 결과 목록, Q-05 열린 문서, Q-06 폴더). 편집 영역과 상태 줄 사이에 열린다
// (UI_UX.md "폴더에서 찾기").
//
// - 폴더 검색은 lib/core/search/folder_search.dart (다른 isolate). 결과는 파일마다 바로 오고, 화면은 50 ms 에 한 번만 다시 그린다.
// - 열려 있는 파일은 디스크가 아니라 편집기의 글에서 찾는다 (저장하지 않은 편집 포함, search_replace.dart). 바꾸기도 편집기에서
//   한다 — 실행 취소할 수 있고 저장은 사용자가 한다. 열려 있지 않은 파일은 디스크에서 바꾼다 (folder_replace.dart).
// - 결과 줄을 누르면 그 파일을 열고 일치를 선택한다 ([FolderSearchPanel.onOpen]).
// - 검색어·옵션·폴더·규칙·결과는 패널을 닫아도 [FolderSearchController] 에 남는다.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/platform/file_paths.dart';
import '../core/search/folder_replace.dart';
import '../core/search/folder_search.dart';
import '../core/search/glob.dart';
import '../core/search/search_query.dart';
import '../core/search/text_search.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import 'editor_document.dart';
import 'search_replace.dart';
import 'workspace.dart';

enum SearchScope { folder, openDocuments }

/// 모두 바꾸기의 결과.
class ReplaceSummary {
  const ReplaceSummary({this.files = 0, this.count = 0, this.changed = 0, this.unencodable = 0, this.failed = 0});

  final int files;
  final int count;
  final int changed;
  final int unencodable;
  final int failed;

  bool get anySkipped => changed + unencodable + failed > 0;
}

class FolderSearchController extends ChangeNotifier {
  FolderSearchController() {
    exclude.text = defaultExcludes;
  }

  final query = TextEditingController();
  final replace = TextEditingController();
  final folder = TextEditingController();
  final include = TextEditingController();
  final exclude = TextEditingController();
  final queryFocus = FocusNode(debugLabel: 'folder-search');

  bool caseSensitive = false;
  bool regex = false;
  bool wholeWord = false;
  bool showReplace = false;
  SearchScope scope = SearchScope.folder;

  final List<FileHits> files = [];
  SearchProgress? progress;
  SearchDone? done;

  /// 접은 결과 ([FileHits.key]).
  final Set<String> collapsed = {};

  Workspace? _workspace;
  String Function(EditorDocument doc)? _titleOf;

  FolderSearch? _search;
  StreamSubscription<FolderSearchEvent>? _subscription;
  Timer? _redraw;
  List<_Row>? _rows;
  int _generation = 0;
  bool _searchingOpen = false;
  int _openScanned = 0;
  final _watch = Stopwatch();

  /// 열린 문서를 찾고 바꿀 작업 공간. 화면이 붙인다.
  void attach(Workspace workspace, String Function(EditorDocument doc) titleOf) {
    _workspace = workspace;
    _titleOf = titleOf;
  }

  bool get running => _searchingOpen || (_search != null && !_search!.finished);

  SearchQuery get currentQuery =>
      SearchQuery(query.text, caseSensitive: caseSensitive, regex: regex, wholeWord: wholeWord);

  int get matchCount => files.fold(0, (n, f) => n + f.matches);

  /// 살펴본 파일·문서 수 (디스크 + 편집기).
  int get scannedCount => (done?.scanned ?? progress?.scanned ?? 0) + _openScanned;

  bool get needsFolder => scope == SearchScope.folder && folder.text.trim().isEmpty;

  /// 폴더 칸이 비어 있으면 [fallbackFolder] 로 채운다 (지금 문서의 폴더).
  void prefill({String? fallbackFolder, String? selection}) {
    if (folder.text.isEmpty && fallbackFolder != null) folder.text = fallbackFolder;
    if (selection != null && selection.isNotEmpty && !selection.contains('\n')) query.text = selection;
    query.selection = TextSelection(baseOffset: 0, extentOffset: query.text.length);
  }

  void toggle({bool? caseSensitive, bool? regex, bool? wholeWord, bool? showReplace}) {
    this.caseSensitive = caseSensitive ?? this.caseSensitive;
    this.regex = regex ?? this.regex;
    this.wholeWord = wholeWord ?? this.wholeWord;
    this.showReplace = showReplace ?? this.showReplace;
    notifyListeners();
  }

  void setScope(SearchScope value) {
    scope = value;
    notifyListeners();
  }

  /// 새로 찾는다. 하던 검색은 멈춘다. 찾을 말(폴더 범위면 폴더도)이 비어 있으면 아무것도 하지 않는다.
  Future<void> start() async {
    final q = currentQuery;
    if (q.isEmpty || q.error != null || needsFolder) return;
    _stop();
    final generation = ++_generation;
    files.clear();
    collapsed.clear();
    progress = null;
    done = null;
    _rows = null;
    _openScanned = 0;
    _watch
      ..reset()
      ..start();
    _searchingOpen = true;
    notifyListeners();

    // 1. 열린 문서: 열린 문서 범위면 모두, 폴더 범위면 그 폴더 안에서 규칙에 맞는 것.
    final root = scope == SearchScope.folder ? Directory(folder.text.trim()).absolute.path : null;
    final include = GlobSet.parse(this.include.text);
    final exclude = GlobSet.parse(this.exclude.text);
    final mine = <(EditorDocument, String)>[];
    for (final doc in _workspace?.documents ?? const <EditorDocument>[]) {
      if (root == null) {
        mine.add((doc, doc.path ?? _titleOf?.call(doc) ?? doc.id));
      } else if (doc.path case final path?) {
        final relative = relativeWithin(root, path);
        if (relative != null && _passes(relative, include, exclude)) mine.add((doc, relative));
      }
    }
    for (final (doc, relative) in mine) {
      final hits = await searchOpenDocument(doc, q, relative: relative);
      if (generation != _generation) return;
      _openScanned++;
      if (hits != null) {
        files.add(hits);
        _rows = null;
      }
    }
    _searchingOpen = false;
    if (root == null) {
      _watch.stop();
      done = SearchDone(
        scanned: 0,
        matchedFiles: files.length,
        matches: matchCount,
        skippedBinary: 0,
        skippedLarge: 0,
        unreadable: 0,
        elapsed: _watch.elapsed,
      );
      notifyListeners();
      return;
    }

    // 2. 디스크: 위에서 편집기로 찾은 파일은 건너뛴다.
    final search = FolderSearch.start(
      q,
      FolderSearchOptions(
        root: root,
        include: this.include.text,
        exclude: this.exclude.text,
        skipPaths: {
          for (final (doc, _) in mine)
            ?doc.path,
        },
      ),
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
    if (_searchingOpen) {
      _generation++;
      _searchingOpen = false;
      done = SearchDone(
        scanned: 0,
        matchedFiles: files.length,
        matches: matchCount,
        skippedBinary: 0,
        skippedLarge: 0,
        unreadable: 0,
        elapsed: _watch.elapsed,
        cancelled: true,
      );
    }
    _search?.cancel();
    notifyListeners();
  }

  void toggleFile(String key) {
    collapsed.contains(key) ? collapsed.remove(key) : collapsed.add(key);
    _rows = null;
    notifyListeners();
  }

  void setAllCollapsed(bool value) {
    collapsed.clear();
    if (value) collapsed.addAll(files.map((f) => f.key));
    _rows = null;
    notifyListeners();
  }

  /// 결과에서 뺀다: 모두 바꾸기가 이 파일을 건드리지 않는다.
  void removeFile(String key) {
    files.removeWhere((f) => f.key == key);
    _rows = null;
    notifyListeners();
  }

  /// 결과에 있는 일치를 모두 바꾼다. 열린 문서는 편집기에서, 나머지는 디스크에서. 화면이 먼저 확인을 받는다.
  Future<ReplaceSummary> replaceAll() async {
    final ws = _workspace;
    if (ws == null || files.isEmpty || running) return const ReplaceSummary();
    final q = currentQuery;
    final template = replace.text;
    var replacedFiles = 0, count = 0, changed = 0, unencodable = 0, failed = 0;
    final disk = <ReplaceTarget>[];
    for (final f in [...files]) {
      final doc = _documentOf(ws, f);
      if (doc != null) {
        final n = replaceInDocument(doc, q, template);
        if (n > 0) {
          replacedFiles++;
          count += n;
        }
      } else if (f.documentId != null) {
        changed++; // 찾은 뒤 닫힌 이름 없는 문서
      } else {
        disk.add(ReplaceTarget(path: f.path, modified: f.modified, length: f.length));
      }
    }
    if (disk.isNotEmpty) {
      for (final r in await replaceInFiles(disk, q, template, copiesDir: ws.copies.dir.path)) {
        switch (r.status) {
          case ReplaceStatus.replaced:
            replacedFiles++;
            count += r.count;
          case ReplaceStatus.changedOnDisk:
            changed++;
          case ReplaceStatus.unencodable:
            unencodable++;
          case ReplaceStatus.failed:
            failed++;
          case ReplaceStatus.noMatches:
            break;
        }
      }
    }
    return ReplaceSummary(
      files: replacedFiles,
      count: count,
      changed: changed,
      unencodable: unencodable,
      failed: failed,
    );
  }

  /// 결과의 파일이 지금 열려 있으면 그 문서.
  EditorDocument? documentOf(FileHits f) {
    final ws = _workspace;
    return ws == null ? null : _documentOf(ws, f);
  }

  static EditorDocument? _documentOf(Workspace ws, FileHits f) {
    for (final d in ws.documents) {
      if (f.documentId != null ? d.id == f.documentId : _isAt(d, f.path)) return d;
    }
    // 찾을 때는 편집기 글이었지만 그 뒤 같은 경로로 다시 열렸을 수 있다.
    if (f.documentId != null && f.path.isNotEmpty) {
      for (final d in ws.documents) {
        if (_isAt(d, f.path)) return d;
      }
    }
    return null;
  }

  static bool _isAt(EditorDocument d, String path) => d.path != null && samePath(d.path!, path);

  /// 폴더 검색과 같은 규칙: 경로의 어느 폴더·파일이 제외에 맞으면 빼고, 포함 규칙이 있으면 파일이 맞아야 한다.
  static bool _passes(String relative, GlobSet include, GlobSet exclude) {
    final parts = relative.split('/');
    for (var i = 0; i < parts.length; i++) {
      if (exclude.matches(parts[i], parts.sublist(0, i + 1).join('/'))) return false;
    }
    return include.isEmpty || include.matches(parts.last, relative);
  }

  List<_Row> get _flat => _rows ??= [
    for (final f in files) ...[
      _Row(f, null),
      if (!collapsed.contains(f.key))
        for (final h in f.hits) _Row(f, h),
    ],
  ];

  void _stop() {
    _generation++;
    _searchingOpen = false;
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
    replace.dispose();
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
    required this.onReplaceAll,
  });

  final FolderSearchController controller;

  /// 결과 줄을 눌렀다: 그 결과의 [line] 줄(0부터) [column] 열에서 [length] 글자를 선택해 연다.
  final void Function(FileHits file, int line, int column, int length) onOpen;
  final VoidCallback onClose;

  /// 폴더 고르기 대화상자. 고른 경로를 돌려준다.
  final Future<String?> Function() onPickFolder;

  /// 모두 바꾸기 단추. 화면이 확인을 받고 [FolderSearchController.replaceAll] 을 부른다.
  final VoidCallback onReplaceAll;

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
                if (c.showReplace) _replaceRow(l10n),
                _filterRow(l10n),
                _status(l10n, theme),
                const Divider(height: 1),
                Expanded(child: _results(l10n, theme)),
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
        Text(
          c.scope == SearchScope.openDocuments ? l10n.folderSearchOpenTitle : l10n.folderSearchTitle,
          key: const ValueKey('folder-search-title'),
          style: theme.textTheme.titleSmall,
        ),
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
      padding: const EdgeInsets.only(left: AppSpacing.xs, right: AppSpacing.md),
      child: Row(
        children: [
          _iconButton(
            c.showReplace ? AppIcons.caretDown : AppIcons.caretRight,
            l10n.findToggleReplace,
            () => c.toggle(showReplace: !c.showReplace),
            key: const ValueKey('folder-search-toggle-replace'),
          ),
          Expanded(
            child: TextField(
              key: const ValueKey('folder-search-query'),
              controller: c.query,
              focusNode: c.queryFocus,
              autofocus: true,
              decoration: InputDecoration(hintText: l10n.findHint, isDense: true, errorText: error),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(c.start()),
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
              error == null ? () => unawaited(c.start()) : null,
              key: const ValueKey('folder-search-start'),
            ),
        ],
      ),
    );
  }

  Widget _replaceRow(AppLocalizations l10n) {
    final canReplace = c.files.isNotEmpty && !c.running && c.done != null && c.done!.error == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl + AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('folder-search-replace'),
              controller: c.replace,
              decoration: InputDecoration(hintText: l10n.findReplaceHint, isDense: true),
              // 미리보기를 바로 바꾼다.
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TextButton(
            key: const ValueKey('folder-search-replace-all'),
            onPressed: canReplace ? widget.onReplaceAll : null,
            child: Text(l10n.findReplaceAll),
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
          onSubmitted: (_) => unawaited(c.start()),
        ),
      ),
    );
    final folderScope = c.scope == SearchScope.folder;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: SegmentedButton<SearchScope>(
              key: const ValueKey('folder-search-scope'),
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(value: SearchScope.folder, label: Text(l10n.folderSearchScopeFolder)),
                ButtonSegment(value: SearchScope.openDocuments, label: Text(l10n.folderSearchScopeOpen)),
              ],
              selected: {c.scope},
              onSelectionChanged: (s) => c.setScope(s.single),
            ),
          ),
          if (folderScope) ...[
            field(c.folder, l10n.folderSearchFolderHint, key: const ValueKey('folder-search-folder'), flex: 3),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: _iconButton(AppIcons.folderSimple, l10n.folderSearchPickFolder, () async {
                final picked = await widget.onPickFolder();
                if (picked != null) {
                  c.folder.text = picked;
                  setState(() {});
                }
              }),
            ),
            field(c.include, l10n.folderSearchIncludeHint, flex: 2),
            field(c.exclude, l10n.folderSearchExcludeHint, flex: 2),
          ] else
            const Spacer(),
        ],
      ),
    );
  }

  Widget _status(AppLocalizations l10n, ThemeData theme) {
    final done = c.done;
    final style = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final errorStyle = style?.copyWith(color: theme.colorScheme.error);
    final parts = <(String, TextStyle?)>[];
    final matches = c.matchCount;
    if (c.needsFolder) {
      parts.add((l10n.folderSearchNoFolder, style));
    } else if (done?.error case final error?) {
      parts.add((error, errorStyle));
    } else if (done != null) {
      final none = matches == 0 && !done.cancelled;
      parts.add((
        none
            ? l10n.findNoResults
            : l10n.folderSearchSummary(
                matches,
                c.files.length,
                c.scannedCount,
                (done.elapsed.inMilliseconds / 1000).toStringAsFixed(1),
              ),
        none ? errorStyle : style,
      ));
      if (done.cancelled) parts.add((l10n.folderSearchCancelled, style));
      if (done.limitReached) parts.add((l10n.folderSearchLimit(matches), errorStyle));
      if (done.skippedBinary + done.skippedLarge + done.unreadable > 0) {
        parts.add((l10n.folderSearchSkipped(done.skippedBinary, done.skippedLarge, done.unreadable), style));
      }
    } else if (c.running) {
      parts.add((l10n.folderSearchSearching(c.scannedCount), style));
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

  Widget _results(AppLocalizations l10n, ThemeData theme) {
    final rows = c._flat;
    final scheme = theme.colorScheme;
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Consolas'],
    );
    final preview = _PreviewStyle(
      found: scheme.tertiaryContainer,
      removed: scheme.errorContainer,
      added: scheme.primaryContainer,
      text: scheme.onSurface,
    );
    // 바꾸기 미리보기: 정규식이면 일치마다 그룹을 푼다.
    final replacing = c.showReplace;
    RegExp? re;
    if (replacing && c.regex) {
      try {
        re = c.currentQuery.compile();
      } on FormatException {
        re = null;
      }
    }
    return ListView.builder(
      itemCount: rows.length,
      itemExtent: 24,
      itemBuilder: (context, i) {
        final row = rows[i];
        final hit = row.hit;
        final f = row.file;
        if (hit == null) {
          final slash = f.relative.lastIndexOf('/');
          final open = !c.collapsed.contains(f.key);
          return InkWell(
            onTap: () => c.toggleFile(f.key),
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm, right: AppSpacing.xs),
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
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontStyle: f.path.isEmpty ? FontStyle.italic : null,
                            ),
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
                  if (replacing)
                    IconButton(
                      key: ValueKey('folder-search-remove-${f.key}'),
                      tooltip: l10n.folderSearchRemoveFile,
                      iconSize: 14,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
                      icon: const AppIcon(AppIcons.x),
                      onPressed: () => c.removeFile(f.key),
                    ),
                ],
              ),
            ),
          );
        }
        final first = hit.spans.first;
        return InkWell(
          onTap: () => widget.onOpen(f, hit.line, first.$1, first.$2),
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
                  child: Text.rich(
                    _preview(hit, mono, preview, replacing ? (re, c.replace.text, c.regex) : null),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 미리보기 글에 일치를 칠한다. 앞 공백은 걷어 낸다. [replacing] 이 있으면 일치를 지운 표시로 두고 바뀔 글을 뒤에 붙인다.
  static TextSpan _preview(LineHit hit, TextStyle? style, _PreviewStyle colors, (RegExp?, String, bool)? replacing) {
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
      final found = text.substring(s, e);
      if (replacing == null) {
        spans.add(
          TextSpan(
            text: found,
            style: colors.painted(colors.found),
          ),
        );
      } else {
        final (re, template, regex) = replacing;
        final m = re?.matchAsPrefix(text, s);
        final replacement = m != null && regex ? expandReplacement(template, m, regex: true) : template;
        spans
          ..add(
            TextSpan(
              text: found,
              style: colors.painted(colors.removed).copyWith(decoration: TextDecoration.lineThrough),
            ),
          )
          ..add(
            TextSpan(
              text: replacement.replaceAll('\n', '↵'),
              style: colors.painted(colors.added),
            ),
          );
      }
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

class _PreviewStyle {
  const _PreviewStyle({required this.found, required this.removed, required this.added, required this.text});

  final Color found;
  final Color removed;
  final Color added;
  final Color text;

  /// 칠한 말: 줄의 흐린 글자색 대신 본문색 굵게 — 옅은 바탕 위에서도 읽힌다.
  TextStyle painted(Color background) =>
      TextStyle(backgroundColor: background, color: text, fontWeight: FontWeight.w700);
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
