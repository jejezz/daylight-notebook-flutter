// 세션 복원(F-04)과 저장하지 않은 글 백업(F-05)을 작업 공간에 잇는다.
//
// - 글이 바뀌면 백업을 예약하고, 저장했거나 탭을 닫으면 백업을 지운다.
// - 탭 목록이 바뀌면 잠시 뒤 세션을 쓴다. 앱을 닫을 때는 [flush] 로 백업과 세션(커서 포함)을 바로 쓴다.
// - 시작할 때 [restore] 가 세션의 탭을 순서대로 되살린다: 백업이 있으면 백업 글(수정됨), 없으면 디스크에서 읽는다.
//   세션에 없는 백업(세션을 쓰기 전에 꺼진 경우)도 뒤에 붙여 되살린다 — 글을 잃지 않는 것이 먼저다.
//
// 앱을 닫을 때 "저장할까요?"를 묻지 않는다. 저장하지 않은 글은 백업으로 남아 다음 실행 때 그대로 돌아온다.

import 'dart:async';
import 'dart:io';

import 'package:re_editor/re_editor.dart';

import '../core/document/backup.dart';
import '../core/text/indent.dart';
import '../core/session/session_store.dart';
import 'editor_document.dart';
import 'file_language.dart';
import 'folding.dart';
import 'workspace.dart';
import '../viewers/viewer.dart';
import '../explorer/folder_sidebar_state.dart';

/// 시작 때 되살린 결과. 화면이 한 번 알린다.
class RestoreReport {
  const RestoreReport({this.tabs = 0, this.unsaved = 0, this.changedOnDisk = 0, this.missing = 0});

  final int tabs;

  /// 백업에서 되살린 저장하지 않은 문서 수.
  final int unsaved;

  /// 백업을 쓴 뒤 디스크의 원래 파일이 바뀐 것. 백업한 글로 열었다.
  final int changedOnDisk;

  /// 세션에 있었지만 파일이 없어져 열지 못한 것.
  final int missing;

  bool get worthTelling => unsaved > 0 || changedOnDisk > 0 || missing > 0;
}

class SessionKeeper {
  SessionKeeper({
    required this.workspace,
    required this.sessions,
    required this.backups,
    Duration backupDelay = const Duration(milliseconds: 1500),
    this.sessionDelay = const Duration(seconds: 1),
    void Function(String id, Object error)? onBackupError,
  }) : scheduler = BackupScheduler(backups, delay: backupDelay, onError: onBackupError);

  final Workspace workspace;
  final SessionStore sessions;
  final BackupStore backups;
  final BackupScheduler scheduler;
  final Duration sessionDelay;

  final _attached = <String, _Attachment>{};
  Timer? _sessionTimer;
  bool _started = false;

  /// 세션과 백업을 읽어 작업 공간을 채운다. 그 뒤로 변경을 지켜본다. 한 번만 부른다.
  Future<RestoreReport> restore() async {
    final session = await sessions.load();
    final stored = {for (final b in await backups.list()) b.id: b};
    final docs = <EditorDocument>[];
    var unsaved = 0, changed = 0, missing = 0;
    var active = 0;
    int? otherActive;
    final panes = <int>[];

    Future<void> fromBackup(StoredBackup b, SessionTab? tab) async {
      final origin = await b.origin();
      if (origin == BackupOrigin.diskChanged) changed++;
      final path = b.meta.path;
      final text = await b.readText();
      final doc = EditorDocument(
        id: b.id,
        path: path,
        untitledNumber: path == null ? (tab?.untitledNumber ?? workspace.takeUntitledNumber()) : null,
        text: text,
        lines: await EditorDocument.prepareLines(text),
        format: b.meta.format,
        diskModified: b.meta.diskModified,
        diskLength: b.meta.diskLength,
        startDirty: true,
      );
      unsaved++;
      docs.add(doc);
      _applyLanguage(doc, tab?.language ?? b.meta.language);
      _applyIndent(doc, tab?.indent ?? b.meta.indent);
      if (tab != null) {
        _applyCursor(doc, tab);
        _applyView(doc, tab);
      }
    }

    for (final (i, tab) in session.tabs.indexed) {
      if (i == session.active) active = docs.length;
      if (i == session.otherActive) otherActive = docs.length;
      final backup = stored.remove(tab.id);
      final before = docs.length;
      try {
        if (backup != null) {
          await fromBackup(backup, tab);
        } else if (tab.path case final path?) {
          // "Hex 로 보기"로 본 글 파일은 다시 Hex 로 (바이너리는 어차피 Hex 로 열린다).
          final doc = await workspace.loadFile(tab.id, path, hex: tab.view == 'hex' ? true : null);
          _applyLanguage(doc, tab.language);
          _applyIndent(doc, tab.indent);
          _applyCursor(doc, tab);
          _applyView(doc, tab);
          docs.add(doc);
        }
        // 백업 없는 이름 없는 탭은 비어 있었다. 되살리지 않는다.
      } on Object {
        missing++;
      }
      if (docs.length > before) panes.add(tab.pane);
    }
    for (final orphan in stored.values) {
      try {
        await fromBackup(orphan, null);
      } on Object {
        // 읽을 수 없는 백업은 그대로 둔다. 지우지 않는다.
      }
    }

    // 폴더 사이드바 (F-09): 폴더가 아직 있을 때만.
    final folder = session.folder;
    workspace.sidebar.restore(
      folder: folder != null && await Directory(folder).exists() ? folder : null,
      visible: session.sidebar,
      width: session.sidebarWidth,
    );
    workspace.adopt(
      docs,
      active: active.clamp(0, docs.isEmpty ? 0 : docs.length - 1),
      panes: panes,
      split: SplitAxis.values.asNameMap()[session.split],
      splitRatio: session.splitRatio,
      otherActive: otherActive,
    );
    _start();
    return RestoreReport(tabs: docs.length, unsaved: unsaved, changedOnDisk: changed, missing: missing);
  }

  /// 예약된 백업과 세션을 지금 쓴다. 앱을 닫기 전에 부른다.
  Future<void> flush() async {
    _sessionTimer?.cancel();
    await scheduler.flushAll();
    await sessions.save(currentSession());
  }

  Session currentSession() {
    // 손대지 않은 빈 새 문서는 남기지 않는다. 지금 탭의 자리는 남긴 탭 안에서 센다.
    final kept = [
      for (final d in workspace.documents)
        if (!(d.isUntitled && !d.dirty)) d,
    ];
    int? indexOf(EditorDocument? d) => d == null || !kept.contains(d) ? null : kept.indexOf(d);
    final sidebar = workspace.sidebar;
    final split = workspace.split;
    final other = split == null ? null : workspace.activeIn(1 - workspace.focusedPane);
    return Session(
      folder: sidebar.folder,
      sidebar: sidebar.visible,
      sidebarWidth: sidebar.width == FolderSidebarState.defaultWidth ? null : sidebar.width,
      active: indexOf(workspace.active) ?? 0,
      split: split?.name,
      splitRatio: split == null || workspace.splitRatio == 0.5 ? null : workspace.splitRatio,
      otherActive: indexOf(other),
      tabs: [for (final d in kept) _tabOf(d, pane: split == null ? 0 : workspace.paneOf(d))],
    );
  }

  void dispose() {
    _sessionTimer?.cancel();
    workspace.removeListener(_sync);
    for (final a in _attached.values) {
      a.detach();
    }
    _attached.clear();
    scheduler.dispose();
  }

  void _start() {
    if (_started) return;
    _started = true;
    workspace.addListener(_sync);
    _sync();
  }

  void _sync() {
    final docs = {for (final d in workspace.documents) d.id: d};
    for (final id in [..._attached.keys]) {
      if (!docs.containsKey(id)) {
        // 탭을 닫았다 (닫기 전 확인은 화면이 했다). 백업은 필요 없다.
        _attached.remove(id)!.detach();
        unawaited(scheduler.clean(id));
      }
    }
    for (final doc in docs.values) {
      if (_attached.containsKey(doc.id)) continue;
      _attached[doc.id] = _Attachment(doc, scheduler, _snapshot);
      if (doc.dirty) scheduler.changed(doc.id, () => _snapshot(doc));
    }
    _sessionTimer?.cancel();
    _sessionTimer = Timer(sessionDelay, () => unawaited(sessions.save(currentSession())));
  }

  /// 지금 줄 목록과 정보를 바로 잡아 두고, 글은 나눠 만든다 (10 MB 를 한 번에 만들면 UI 가 40 ms 멈췄다).
  /// 줄 목록은 바뀌지 않는 객체라 만드는 사이에 입력이 있어도 이 순간의 글이 된다.
  static Future<(String, BackupMeta)> _snapshot(EditorDocument doc) async {
    final lines = doc.controller.codeLines;
    final meta = BackupMeta(
      path: doc.path,
      format: doc.format,
      diskModified: doc.diskModified,
      diskLength: doc.diskLength,
      language: doc.chosenLanguageId,
      indent: doc.chosenIndent,
    );
    return (await EditorDocument.textInSlices(lines), meta);
  }

  static SessionTab _tabOf(EditorDocument d, {int pane = 0}) {
    final s = d.controller.selection;
    final lines = d.controller.codeLines;
    final collapsed = s.baseIndex == s.extentIndex && s.baseOffset == s.extentOffset;
    // 접힌 줄이 있으면 보이는 줄 번호가 실제와 다르다. 다음 실행은 펴진 채 열리므로 실제 줄 번호로 남긴다.
    return SessionTab(
      id: d.id,
      path: d.path,
      untitledNumber: d.untitledNumber,
      cursorLine: realLineOf(lines, s.extentIndex),
      cursorColumn: s.extentOffset,
      language: d.chosenLanguageId,
      anchorLine: collapsed ? null : realLineOf(lines, s.baseIndex),
      anchorColumn: collapsed ? null : s.baseOffset,
      topLine: d.restoreTopLine ?? realLineOf(lines, d.topIndex.clamp(0, lines.length - 1)),
      folds: d.restoreFolds ?? foldedLines(lines),
      bookmarks: d.bookmarks,
      pane: pane,
      view: d.hex ? 'hex' : (d.viewMode == ViewMode.edit ? null : d.viewMode.name),
      indent: d.chosenIndent,
    );
  }

  /// 지난번에 직접 고른 언어를 다시 고른다. 없어진 언어 id 면 판별한 언어를 그대로 둔다.
  static void _applyLanguage(EditorDocument doc, String? id) {
    final language = id == null ? null : FileLanguage.byId(id);
    if (language != null) doc.chooseLanguage(language);
  }

  /// 지난번에 직접 고른 들여쓰기를 다시 고른다. 모르는 값이면 판별한 것을 그대로 둔다.
  static void _applyIndent(EditorDocument doc, String? saved) {
    final style = IndentStyle.decode(saved);
    if (style != null) doc.setIndent(style);
  }

  /// 보기 방식. 모르는 값은 편집으로.
  static void _applyView(EditorDocument doc, SessionTab tab) {
    final mode = ViewMode.values.asNameMap()[tab.view];
    if (mode != null) doc.setViewMode(mode);
  }

  static void _applyCursor(EditorDocument doc, SessionTab tab) {
    final lines = doc.controller.codeLines;
    final count = lines.length;
    if (count == 0) return;
    (int, int) clamp(int line, int column) {
      final l = line.clamp(0, count - 1);
      return (l, column.clamp(0, lines[l].length));
    }

    final (extentLine, extentColumn) = clamp(tab.cursorLine, tab.cursorColumn);
    final (baseLine, baseColumn) = tab.anchorLine == null
        ? (extentLine, extentColumn)
        : clamp(tab.anchorLine!, tab.anchorColumn ?? 0);
    doc.controller.selection = CodeLineSelection(
      baseIndex: baseLine,
      baseOffset: baseColumn,
      extentIndex: extentLine,
      extentOffset: extentColumn,
    );
    if (tab.bookmarks.isNotEmpty) doc.restoreBookmarks(tab.bookmarks);
    final folds = [
      for (final f in tab.folds)
        if (f >= 0 && f < count) f,
    ];
    if (folds.isNotEmpty) doc.restoreFolds = folds;
    if (tab.topLine case final top?) {
      doc.restoreTopLine = top.clamp(0, count - 1);
    } else {
      doc.revealCursor = extentLine > 0 || extentColumn > 0;
    }
  }
}

/// 문서 하나를 지켜본다: 글이 바뀌면 백업 예약, 저장해 깨끗해지면 백업 지움.
class _Attachment {
  _Attachment(this.doc, this.scheduler, this.snapshot) {
    doc.edits.addListener(_onEdit);
    doc.addListener(_onState);
  }

  final EditorDocument doc;
  final BackupScheduler scheduler;
  final Future<(String, BackupMeta)> Function(EditorDocument) snapshot;

  void _onEdit() {
    if (doc.dirty) scheduler.changed(doc.id, () => snapshot(doc));
  }

  /// 글을 고치지 않고도 수정됨이 될 수 있다: 인코딩·줄끝 변경, 디스크에서 파일이 지워짐(글이 앱에만 남는다).
  /// 그때도 백업을 예약한다.
  void _onState() {
    if (doc.dirty) {
      scheduler.changed(doc.id, () => snapshot(doc));
    } else {
      unawaited(scheduler.clean(doc.id));
    }
  }

  void detach() {
    // 이미 닫혀 dispose 된 문서여도 removeListener 는 괜찮다.
    try {
      doc.edits.removeListener(_onEdit);
      doc.removeListener(_onState);
    } on Object {
      // dispose 뒤라면 무시한다.
    }
  }
}
