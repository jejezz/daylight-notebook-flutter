// 열린 문서들과 지금 보는 문서. 메인 화면의 세 가지 시작 동작(열기·새 파일·클립보드에서 가져오기)이 여기로 온다.
//
// 화면 분할 (F-10): 영역이 하나 또는 둘이다. 문서마다 한 영역에 속하고 (같은 문서를 두 영역에서 보는 것은 F-11, M5),
// 영역마다 보는 탭이 따로 있다. [active] 는 포커스가 있는 영역의 탭이라 명령·상태 줄이 그것을 쓴다.
// [documents] 는 두 영역을 합친 탭 순서다 — 세션·디스크 확인·빠른 전환이 이것을 쓰고, 영역의 탭 줄은 그중 제 것만 보인다.
// 한쪽 영역의 탭이 모두 닫히거나 옮겨 가면 분할이 풀린다.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/document/backup.dart';
import '../core/text/indent.dart';
import '../core/document/document_io.dart';
import '../core/document/huge_text.dart';
import '../core/document/image_kind.dart';
import '../core/document/safe_write.dart';
import '../core/document/text_codec.dart';
import '../core/document/text_format.dart';
import '../core/platform/file_paths.dart';
import '../core/session/recent_files.dart';
import 'compare_data.dart';
import 'huge_file.dart';
import 'editor_document.dart';
import '../explorer/folder_sidebar_state.dart';

/// 분할 방향: [row] 는 좌우, [column] 은 상하.
enum SplitAxis { row, column }

class Workspace extends ChangeNotifier {
  Workspace({required this.copies, this.recent, bool? windows}) : _windows = windows ?? Platform.isWindows {
    // 사이드바가 바뀌면 세션을 다시 쓰게 알린다.
    sidebar.addListener(notifyListeners);
  }

  final SaveCopies copies;

  /// 폴더 사이드바 (F-09).
  final sidebar = FolderSidebarState();

  /// 열거나 저장한 파일을 적는다 (F-07). 시험에서는 없을 수 있다.
  final RecentFiles? recent;
  final bool _windows;

  final List<EditorDocument> _documents = [];
  int _nextUntitled = 1;

  /// 문서가 속한 영역 (0 또는 1). 없으면 0.
  final Map<EditorDocument, int> _paneOf = Map.identity();

  /// 영역마다 보는 탭.
  final List<EditorDocument?> _paneActive = [null, null];
  int _focusedPane = 0;
  SplitAxis? _split;
  double _splitRatio = 0.5;

  static const minSplitRatio = 0.15;
  static const maxSplitRatio = 0.85;

  List<EditorDocument> get documents => List.unmodifiable(_documents);
  EditorDocument? get active => _paneActive[_focusedPane];
  bool get isEmpty => _documents.isEmpty;

  // ── 화면 분할 (F-10) ──────────────────────────────

  /// 분할 방향. 나뉘지 않았으면 null.
  SplitAxis? get split => _split;
  bool get isSplit => _split != null;

  /// 첫 영역이 차지하는 몫 (0.15–0.85).
  double get splitRatio => _splitRatio;

  /// 포커스가 있는 영역.
  int get focusedPane => _focusedPane;

  int paneOf(EditorDocument doc) => _paneOf[doc] ?? 0;

  /// [pane] 영역의 탭들 (탭 순서).
  List<EditorDocument> documentsIn(int pane) => [
    for (final d in _documents)
      if (paneOf(d) == pane) d,
  ];

  /// [pane] 영역에서 보는 탭.
  EditorDocument? activeIn(int pane) => _paneActive[pane];

  /// 지금 탭을 다른 영역으로 옮길 수 있는지: 나뉘어 있거나, 이 영역에 탭이 둘 이상.
  bool get canMoveToOtherPane => active != null && (isSplit || documentsIn(_focusedPane).length >= 2);

  /// [doc] 을 다른 영역으로 옮기고 그 영역에 포커스를 준다. 나뉘지 않았으면 [axis] 로 나눈다.
  void moveToOtherPane(EditorDocument doc, {SplitAxis axis = SplitAxis.row}) {
    if (!_documents.contains(doc)) return;
    final from = paneOf(doc);
    if (!isSplit && documentsIn(from).length < 2) return;
    _split ??= axis;
    final to = 1 - from;
    _leave(doc, from);
    _paneOf[doc] = to;
    _paneActive[to] = doc;
    _focusedPane = to;
    _collapseIfEmpty();
    notifyListeners();
  }

  /// 포커스를 [pane] 영역으로 (편집기에 포커스가 가거나 그 영역의 탭을 누를 때).
  void focusPane(int pane) {
    if (!isSplit || pane == _focusedPane || _paneActive[pane] == null) return;
    _focusedPane = pane;
    notifyListeners();
  }

  void setSplitAxis(SplitAxis axis) {
    if (_split == null || _split == axis) return;
    _split = axis;
    notifyListeners();
  }

  void setSplitRatio(double ratio) {
    final r = ratio.clamp(minSplitRatio, maxSplitRatio);
    if (r == _splitRatio) return;
    _splitRatio = r;
    notifyListeners();
  }

  /// 분할을 푼다: 모든 탭이 한 영역으로, 보던 탭은 그대로 본다.
  void unsplit() {
    if (!isSplit) return;
    final keep = active;
    _paneOf.clear();
    _paneActive
      ..[0] = keep ?? (_documents.isEmpty ? null : _documents.first)
      ..[1] = null;
    _focusedPane = 0;
    _split = null;
    notifyListeners();
  }

  /// [doc] 이 [pane] 에서 빠진다: 그 영역이 보던 탭이면 앞 탭(없으면 다음 탭)을 본다.
  void _leave(EditorDocument doc, int pane) {
    if (!identical(_paneActive[pane], doc)) return;
    final docs = documentsIn(pane);
    final i = docs.indexOf(doc);
    docs.removeAt(i);
    _paneActive[pane] = docs.isEmpty ? null : docs[(i - 1).clamp(0, docs.length - 1)];
  }

  /// 한쪽 영역이 비면 분할을 푼다. 남은 영역이 첫 영역이 된다.
  void _collapseIfEmpty() {
    if (!isSplit) return;
    final empty = _paneActive.indexWhere((d) => d == null);
    if (empty < 0) return;
    final keep = _paneActive[1 - empty];
    _paneOf.clear();
    _paneActive
      ..[0] = keep
      ..[1] = null;
    _focusedPane = 0;
    _split = null;
  }

  /// 새 문서의 기본 형식: UTF-8, BOM 없음, OS 의 줄끝.
  TextFormat get defaultFormat => TextFormat(
    encoding: TextEncoding.utf8,
    lineEnding: LineEnding.platformDefault(windows: _windows),
  );

  /// 빈 새 문서.
  EditorDocument newFile() =>
      _add(EditorDocument(id: newBackupId(), untitledNumber: _takeUntitledNumber(), text: '', format: defaultFormat));

  /// 클립보드 글로 새 문서를 만든다. 아직 어디에도 저장되지 않았으므로 처음부터 "수정됨"이다.
  /// 줄끝은 클립보드 글에 쓰인 것을 따르고, 없으면 OS 의 것.
  EditorDocument fromClipboard(String text) {
    final normalized = normalizeLineEndings(text);
    return _add(
      EditorDocument(
        id: newBackupId(),
        untitledNumber: _takeUntitledNumber(),
        text: normalized.text,
        format: defaultFormat.copyWith(lineEnding: normalized.lines.dominant),
        mixedLineEndings: normalized.lines.mixed,
        longLines: normalized.lines.longestLine > DocumentLimits.longLine,
        startDirty: true,
      ),
    );
  }

  /// [path] 를 연다. 이미 열려 있으면 그 탭으로 간다. 읽기 실패는 [FileSystemException].
  Future<EditorDocument> open(String path) async {
    final existing = _documents.indexWhere((d) => d.path != null && samePath(d.path!, path));
    if (existing >= 0) {
      activate(existing);
      return _documents[existing];
    }
    final doc = await loadFile(newBackupId(), path);
    recent?.add(path);
    // 처음 연 것이 손대지 않은 빈 새 문서 하나뿐이면 그 자리를 쓴다.
    final blank =
        _documents.length == 1 &&
        _documents.single.isUntitled &&
        !_documents.single.dirty &&
        !_documents.single.viewOnly;
    if (blank && _documents.single.controller.text.isEmpty) {
      final old = _documents.removeAt(0);
      old.removeListener(notifyListeners);
      old.dispose();
      _paneOf.clear();
      _paneActive
        ..[0] = null
        ..[1] = null;
      _focusedPane = 0;
      _split = null;
    }
    return _add(doc);
  }

  /// 파일을 문서로 읽는다: 그림(W-02)이면 그림 문서, 바이너리면 Hex 문서(W-04), 아니면 글. 열기·세션 복원이 같이 쓴다.
  /// [hex] 가 true 면 무엇이든 Hex 로, false 면 무엇이든 글로 (보기 메뉴의 "Hex 로 보기"·"글로 보기").
  Future<EditorDocument> loadFile(String id, String path, {bool? hex}) async {
    final (head, stat) = await _head(path);
    if (stat != null) {
      if (hex == true) return EditorDocument.hex(id, path, modified: stat.modified, length: stat.size);
      if (hex == null) {
        if (ImageKind.sniff(head) case final kind?) {
          return EditorDocument.image(id, path, kind, modified: stat.modified, length: stat.size);
        }
        if (looksBinary(head, fileLength: stat.size)) {
          return EditorDocument.hex(id, path, modified: stat.modified, length: stat.size);
        }
      }
      // 초대형 글 (W-09, PLAN.md §4.3): 편집기 없이 줄 색인으로 읽기 전용.
      if (sizeClassOf(stat.size) == SizeClass.huge) {
        final e = detectHugeEncoding(head);
        return EditorDocument.huge(
          id,
          path,
          HugeFile(e.encoding, bomLength: e.bomLength, confident: e.confident),
          modified: stat.modified,
          length: stat.size,
        );
      }
    }
    final loaded = await readDocument(path, defaultLineEnding: defaultFormat.lineEnding);
    return EditorDocument.fromLoaded(id, loaded, lines: await EditorDocument.prepareLines(loaded.text));
  }

  /// 파일 앞 64 KB 와 정보. 읽지 못하면 정보가 null (글로 읽어 보고 그쪽에서 알린다).
  static Future<(Uint8List, FileStat?)> _head(String path) async {
    RandomAccessFile? file;
    try {
      final stat = await File(path).stat();
      if (stat.type != FileSystemEntityType.file) return (Uint8List(0), null);
      file = await File(path).open();
      return (await file.read(64 * 1024), stat);
    } on FileSystemException {
      return (Uint8List(0), null);
    } finally {
      await file?.close();
    }
  }

  /// [doc] 을 Hex 로([hex]) 또는 글로 다시 연다. 같은 자리의 탭을 바꾼다. 고친 글 문서에는 쓰지 않는다 — 화면이 먼저 막는다.
  Future<EditorDocument> reopenAs(EditorDocument doc, {required bool hex}) async {
    final path = doc.path;
    if (!_documents.contains(doc) || path == null) throw ArgumentError('not an open file');
    return _replace(doc, await loadFile(newBackupId(), path, hex: hex));
  }

  /// 비교 탭을 연다 (W-07). 포커스가 있는 영역의 지금 탭 뒤에.
  EditorDocument openCompare(CompareData data) => _add(EditorDocument.comparison(newBackupId(), data));

  /// [doc] 을 [path] (없으면 원래 경로)에 저장한다. 표현할 수 없는 글자가 있으면 [Unencodable],
  /// I/O 실패는 [SaveException].
  Future<SaveResult> save(EditorDocument doc, {String? path}) async {
    // 같은 문서를 겹쳐 쓰지 않는다 (직접 저장과 자동 저장): 앞의 것이 끝난 뒤에.
    for (var earlier = _saving[doc]; earlier != null; earlier = _saving[doc]) {
      await earlier;
    }
    final done = Completer<void>();
    _saving[doc] = done.future;
    try {
      final target = path ?? doc.path;
      if (target == null) throw ArgumentError('an untitled document needs a path');
      // 쓰는 동안에도 입력할 수 있다: 쓰는 글과 형식을 지금 잡아 둔다.
      final lines = doc.controller.codeLines;
      final format = doc.format;
      final result = await saveDocument(target, doc.controller.text, format, copies);
      if (result is Saved && _documents.contains(doc)) {
        doc.markSaved(result, written: lines, writtenFormat: format);
        recent?.add(target);
        notifyListeners();
      }
      return result;
    } finally {
      _saving.remove(doc);
      done.complete();
    }
  }

  final _saving = <EditorDocument, Future<void>>{};

  /// [doc] 을 쓰는 중인지.
  bool isSaving(EditorDocument doc) => _saving.containsKey(doc);

  bool _checking = false;

  /// 열린 파일이 앱 밖에서 바뀌었는지 본다 (F-06). 창에 돌아올 때와 몇 초마다 부른다.
  /// 고치지 않은 문서는 조용히 다시 읽고, 고치던 문서는 표시만 해서 사용자가 고르게 한다. 시각만 바뀌고 글이 같으면 없던 일로 한다.
  Future<void> checkDisk() async {
    if (_checking) return;
    _checking = true;
    try {
      for (final doc in [..._documents]) {
        final path = doc.path;
        if (path == null || isSaving(doc)) continue;
        final stat = await File(path).stat();
        // 우리가 쓰는 중인 파일은 바깥 변경이 아니다.
        if (!_documents.contains(doc) || isSaving(doc)) continue;
        if (stat.type == FileSystemEntityType.notFound) {
          doc.markExternal(ExternalChange.deleted);
          continue;
        }
        final stamp = (modified: stat.modified, length: stat.size);
        if (doc.viewOnly) {
          // 보기만 하는 문서(그림·Hex·초대형)는 고칠 수 없으니 바뀌면 그냥 다시 보인다.
          if (doc.external == ExternalChange.deleted) doc.external = ExternalChange.none;
          if (doc.diskModified != stat.modified || doc.diskLength != stat.size) {
            doc.diskChanged(stat.modified, stat.size);
          }
          continue;
        }
        final inSync =
            doc.diskModified != null &&
            stat.modified.isAtSameMomentAs(doc.diskModified!) &&
            stat.size == doc.diskLength &&
            doc.external == ExternalChange.none;
        if (inSync || doc.externalStamp == stamp) continue;
        final LoadedDocument loaded;
        try {
          loaded = await readDocument(path, defaultLineEnding: defaultFormat.lineEnding);
        } on FileSystemException {
          continue; // 쓰는 도중이었을 수 있다 — 다음에 다시 본다.
        }
        if (!_documents.contains(doc)) continue;
        if (loaded.text == doc.controller.text && loaded.format == doc.format) {
          doc.sameAsDisk(loaded.modified, loaded.byteLength);
        } else if (!doc.dirty || (doc.external == ExternalChange.deleted && !_editedSinceLoad(doc))) {
          doc.reloadFrom(loaded);
        } else {
          doc.markExternal(ExternalChange.modified, stamp: stamp);
        }
      }
    } finally {
      _checking = false;
    }
  }

  /// 지워졌다 돌아온 파일에서, 지워지기 전에 사용자가 고친 것이 있었는지.
  static bool _editedSinceLoad(EditorDocument doc) {
    final was = doc.external;
    doc.external = ExternalChange.none;
    final edited = doc.dirty;
    doc.external = was;
    return edited;
  }

  /// 사용자가 디스크 쪽을 골랐다: 디스크의 글로 바꾼다.
  Future<void> reloadFromDisk(EditorDocument doc) async {
    final path = doc.path;
    if (path == null) return;
    if (doc.viewOnly) {
      final stat = await File(path).stat();
      if (_documents.contains(doc)) doc.diskChanged(stat.modified, stat.size);
      return;
    }
    final loaded = await readDocument(path, defaultLineEnding: defaultFormat.lineEnding);
    if (_documents.contains(doc)) doc.reloadFrom(loaded);
  }

  /// 시작할 때 세션에서 되살린 문서들을 받는다. 새 문서 번호는 되살린 것 다음부터.
  /// [panes] 는 문서마다의 영역, [otherActive] 는 [active] 가 아닌 영역이 보던 탭 ([docs] 안의 자리).
  /// 한쪽 영역이 비면 나누지 않는다.
  void adopt(
    List<EditorDocument> docs, {
    int active = 0,
    List<int>? panes,
    SplitAxis? split,
    double? splitRatio,
    int? otherActive,
  }) {
    for (final (i, doc) in docs.indexed) {
      _documents.add(doc);
      doc.addListener(notifyListeners);
      if (doc.untitledNumber case final n? when n >= _nextUntitled) _nextUntitled = n + 1;
      if (split != null && panes != null && i < panes.length && panes[i] == 1) _paneOf[doc] = 1;
    }
    if (splitRatio != null) _splitRatio = splitRatio.clamp(minSplitRatio, maxSplitRatio);
    if (_documents.isNotEmpty) {
      final focused = _documents[active.clamp(0, _documents.length - 1)];
      _focusedPane = paneOf(focused);
      _paneActive[_focusedPane] = focused;
      final other = 1 - _focusedPane;
      final inOther = documentsIn(other);
      final wanted = otherActive != null && otherActive >= 0 && otherActive < docs.length ? docs[otherActive] : null;
      _paneActive[other] = inOther.isEmpty ? null : (inOther.contains(wanted) ? wanted : inOther.first);
      _split = split;
      _collapseIfEmpty();
    }
    notifyListeners();
  }

  /// 세션에서 쓴다: 다음 새 문서 번호를 하나 받는다.
  int takeUntitledNumber() => _takeUntitledNumber();

  /// 디스크의 파일을 [encoding] 으로 다시 읽어 같은 자리의 탭을 바꾼다 (C-04). 수정한 문서에는 쓰지 않는다 —
  /// 화면이 먼저 막는다. 새 문서는 새 id 를 받아 세션·백업이 다른 문서로 다룬다.
  Future<EditorDocument> reopen(EditorDocument doc, TextEncoding encoding) async {
    final index = _documents.indexOf(doc);
    final path = doc.path;
    if (index < 0 || path == null) throw ArgumentError('not an open file');
    final loaded = await readDocument(path, encoding: encoding, defaultLineEnding: defaultFormat.lineEnding);
    final next = EditorDocument.fromLoaded(
      newBackupId(),
      loaded,
      lines: await EditorDocument.prepareLines(loaded.text),
    );
    if (IndentStyle.decode(doc.chosenIndent) case final style?) next.setIndent(style);
    return _replace(doc, next, index: index);
  }

  /// 같은 자리의 탭을 [next] 로 바꾼다 (영역·보던 탭도 넘긴다). [doc] 은 버린다.
  EditorDocument _replace(EditorDocument doc, EditorDocument next, {int? index}) {
    index ??= _documents.indexOf(doc);
    if (index < 0) {
      next.dispose();
      return doc;
    }
    _documents[index] = next;
    if (_paneOf.remove(doc) case final pane?) _paneOf[next] = pane;
    for (var p = 0; p < 2; p++) {
      if (identical(_paneActive[p], doc)) _paneActive[p] = next;
    }
    next.addListener(notifyListeners);
    doc.removeListener(notifyListeners);
    doc.dispose();
    notifyListeners();
    return next;
  }

  /// [index] 번째 탭 ([documents] 의 자리)을 그 영역에서 보고 그 영역에 포커스를 준다.
  void activate(int index) {
    if (index < 0 || index >= _documents.length) return;
    activateDocument(_documents[index]);
  }

  void activateDocument(EditorDocument doc) {
    if (!_documents.contains(doc)) return;
    final pane = paneOf(doc);
    if (identical(_paneActive[pane], doc) && _focusedPane == pane) return;
    _paneActive[pane] = doc;
    _focusedPane = pane;
    notifyListeners();
  }

  /// 확인은 화면이 먼저 한다. 여기서는 바로 닫는다.
  void close(EditorDocument doc) {
    final index = _documents.indexOf(doc);
    if (index < 0) return;
    if (doc.path case final path?) {
      _closedPaths
        ..remove(path)
        ..add(path);
      if (_closedPaths.length > 20) _closedPaths.removeAt(0);
    }
    final pane = paneOf(doc);
    _leave(doc, pane);
    _documents.removeAt(index);
    _paneOf.remove(doc);
    doc.removeListener(notifyListeners);
    doc.dispose();
    _collapseIfEmpty();
    if (_paneActive[_focusedPane] == null) _focusedPane = 0;
    notifyListeners();
  }

  /// 새 탭은 포커스가 있는 영역의 지금 탭 바로 뒤에 들어간다.
  EditorDocument _add(EditorDocument doc) {
    final current = active;
    _documents.insert(current == null ? _documents.length : _documents.indexOf(current) + 1, doc);
    if (_focusedPane == 1) _paneOf[doc] = 1;
    _paneActive[_focusedPane] = doc;
    doc.addListener(notifyListeners);
    notifyListeners();
    return doc;
  }

  int _takeUntitledNumber() => _nextUntitled++;

  // ── 탭 순서·닫은 탭 (F-02) ──────────────────────────────

  /// 닫은 파일 탭 (최근 것이 끝). 이름 없는 문서는 되살릴 글이 없어 넣지 않는다.
  final List<String> _closedPaths = [];

  bool get canReopenClosed => _closedPaths.isNotEmpty;

  /// 마지막에 닫은 파일을 다시 연다. 그새 없어진 파일은 건너뛴다. 열 것이 없으면 null.
  Future<EditorDocument?> reopenClosed() async {
    while (_closedPaths.isNotEmpty) {
      final path = _closedPaths.removeLast();
      if (await File(path).exists()) return open(path);
    }
    notifyListeners();
    return null;
  }

  /// 탭을 [from] 에서 [to] 로 옮긴다 ([documents] 의 자리, [to] 는 옮긴 뒤의 자리). 보던 탭은 그대로 본다.
  void move(int from, int to) {
    if (from == to || from < 0 || from >= _documents.length) return;
    final doc = _documents.removeAt(from);
    _documents.insert(to.clamp(0, _documents.length), doc);
    notifyListeners();
  }

  /// [pane] 영역의 탭 줄 안에서 [from] 번째 탭을 [to] 로 옮긴다. 다른 영역의 탭 자리는 그대로다.
  void moveInPane(int pane, int from, int to) {
    final local = documentsIn(pane);
    if (from == to || from < 0 || from >= local.length) return;
    final slots = [
      for (final (i, d) in _documents.indexed)
        if (paneOf(d) == pane) i,
    ];
    local.insert(to.clamp(0, local.length - 1), local.removeAt(from));
    for (final (k, slot) in slots.indexed) {
      _documents[slot] = local[k];
    }
    notifyListeners();
  }

  /// 저장하다 꺼져 남은 원본 복사본을 이름 없는 새 문서로 연다 (사용자가 다른 이름으로 저장해 되살린다).
  Future<EditorDocument> openSaveCopy(PendingSaveCopy copy) async {
    final loaded = await readDocument(copy.copyPath, defaultLineEnding: defaultFormat.lineEnding);
    return _add(
      EditorDocument(
        id: newBackupId(),
        untitledNumber: _takeUntitledNumber(),
        text: loaded.text,
        format: loaded.format,
        lines: await EditorDocument.prepareLines(loaded.text),
        startDirty: true,
      ),
    );
  }

  @override
  void dispose() {
    sidebar
      ..removeListener(notifyListeners)
      ..dispose();
    for (final d in _documents) {
      d.removeListener(notifyListeners);
      d.dispose();
    }
    _documents.clear();
    _paneOf.clear();
    super.dispose();
  }
}
