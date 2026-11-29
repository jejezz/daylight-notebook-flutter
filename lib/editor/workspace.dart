// 열린 문서들과 지금 보는 문서. 메인 화면의 세 가지 시작 동작(열기·새 파일·클립보드에서 가져오기)이 여기로 온다.
// 탭 순서 바꾸기·닫은 탭 다시 열기·세션 복원(F-02, F-04)은 M1 2단계에서 더한다.

import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/document/backup.dart';
import '../core/document/document_io.dart';
import '../core/document/safe_write.dart';
import '../core/document/text_codec.dart';
import '../core/document/text_format.dart';
import '../core/session/recent_files.dart';
import 'editor_document.dart';
import '../explorer/folder_sidebar_state.dart';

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
  int _active = -1;
  int _nextUntitled = 1;

  List<EditorDocument> get documents => List.unmodifiable(_documents);
  EditorDocument? get active => _active < 0 ? null : _documents[_active];
  bool get isEmpty => _documents.isEmpty;

  /// 새 문서의 기본 형식: UTF-8, BOM 없음, OS 의 줄끝.
  TextFormat get defaultFormat =>
      TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.platformDefault(windows: _windows));

  /// 빈 새 문서.
  EditorDocument newFile() => _add(
    EditorDocument(id: newBackupId(), untitledNumber: _takeUntitledNumber(), text: '', format: defaultFormat),
  );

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
    final existing = _documents.indexWhere((d) => d.path == path);
    if (existing >= 0) {
      activate(existing);
      return _documents[existing];
    }
    final loaded = await readDocument(path, defaultLineEnding: defaultFormat.lineEnding);
    final doc = EditorDocument.fromLoaded(newBackupId(), loaded, lines: await EditorDocument.prepareLines(loaded.text));
    recent?.add(path);
    // 처음 연 것이 손대지 않은 빈 새 문서 하나뿐이면 그 자리를 쓴다.
    final blank = _documents.length == 1 && _documents.single.isUntitled && !_documents.single.dirty;
    if (blank && _documents.single.controller.text.isEmpty) {
      _documents.removeAt(0).dispose();
      _active = -1;
    }
    return _add(doc);
  }

  /// [doc] 을 [path] (없으면 원래 경로)에 저장한다. 표현할 수 없는 글자가 있으면 [Unencodable],
  /// I/O 실패는 [SaveException].
  Future<SaveResult> save(EditorDocument doc, {String? path}) async {
    final target = path ?? doc.path;
    if (target == null) throw ArgumentError('an untitled document needs a path');
    final result = await saveDocument(target, doc.controller.text, doc.format, copies);
    if (result is Saved) {
      doc.markSaved(result);
      recent?.add(target);
      notifyListeners();
    }
    return result;
  }

  bool _checking = false;

  /// 열린 파일이 앱 밖에서 바뀌었는지 본다 (F-06). 창에 돌아올 때와 몇 초마다 부른다.
  /// 고치지 않은 문서는 조용히 다시 읽고, 고치던 문서는 표시만 해서 사용자가 고르게 한다. 시각만 바뀌고 글이 같으면 없던 일로 한다.
  Future<void> checkDisk() async {
    if (_checking) return;
    _checking = true;
    try {
      for (final doc in [..._documents]) {
        final path = doc.path;
        if (path == null) continue;
        final stat = await File(path).stat();
        if (!_documents.contains(doc)) continue;
        if (stat.type == FileSystemEntityType.notFound) {
          doc.markExternal(ExternalChange.deleted);
          continue;
        }
        final stamp = (modified: stat.modified, length: stat.size);
        final inSync = doc.diskModified != null &&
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
    final loaded = await readDocument(path, defaultLineEnding: defaultFormat.lineEnding);
    if (_documents.contains(doc)) doc.reloadFrom(loaded);
  }

  /// 시작할 때 세션에서 되살린 문서들을 받는다. 새 문서 번호는 되살린 것 다음부터.
  void adopt(List<EditorDocument> docs, {int active = 0}) {
    for (final doc in docs) {
      _documents.add(doc);
      doc.addListener(notifyListeners);
      if (doc.untitledNumber case final n? when n >= _nextUntitled) _nextUntitled = n + 1;
    }
    if (_documents.isNotEmpty) _active = active.clamp(0, _documents.length - 1);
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
    final next = EditorDocument.fromLoaded(newBackupId(), loaded, lines: await EditorDocument.prepareLines(loaded.text));
    _documents[index] = next;
    next.addListener(notifyListeners);
    doc.removeListener(notifyListeners);
    doc.dispose();
    notifyListeners();
    return next;
  }

  void activate(int index) {
    if (index == _active || index < 0 || index >= _documents.length) return;
    _active = index;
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
    _documents.removeAt(index);
    doc.removeListener(notifyListeners);
    doc.dispose();
    if (_documents.isEmpty) {
      _active = -1;
    } else if (_active >= index) {
      _active = (_active - 1).clamp(0, _documents.length - 1);
    }
    notifyListeners();
  }

  EditorDocument _add(EditorDocument doc) {
    _documents.insert(_active + 1, doc);
    _active++;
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

  /// 탭을 [from] 에서 [to] 로 옮긴다 ([to] 는 옮긴 뒤의 자리). 보던 탭은 그대로 본다.
  void move(int from, int to) {
    if (from == to || from < 0 || from >= _documents.length) return;
    final active = this.active;
    final doc = _documents.removeAt(from);
    _documents.insert(to.clamp(0, _documents.length), doc);
    if (active != null) _active = _documents.indexOf(active);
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
    super.dispose();
  }
}
