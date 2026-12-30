// 메인 화면. 문서가 없으면 시작 화면(열기·새 파일·클립보드에서 가져오기), 있으면 탭과 편집기.
// 시작 화면은 ui-ux.md §6 의 빈 상태(주 행동 하나)와 다르게 행동이 셋이다 — UI_UX.md 에 적었다.
// 파일 끌어다 놓기(O-01)는 창 전체가 받는다 (ui-ux.md §7). 끄는 동안 창 테두리를 강조한다.
// 주 행동은 "열기" 하나만 FilledButton 이고 나머지 둘은 보조 버튼이다.

import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../core/text/convert.dart';
import '../core/text/code_mask.dart';
import '../core/platform/save_dialog.dart';
import '../core/document/document_io.dart';
import '../core/document/safe_write.dart';
import '../core/platform/file_paths.dart';
import '../core/platform/open_requests.dart';
import '../core/platform/open_target.dart';
import '../core/platform/shell_actions.dart';
import '../commands/command.dart';
import '../l10n/app_localizations.dart';
import '../settings/settings_dialog.dart';
import '../theme/app_theme.dart';
import '../window/app_bar_title.dart';
import '../window/full_screen.dart';
import '../window/window_title.dart';
import 'auto_save.dart';
import 'editor_commands.dart';
import 'editor_context_menu.dart';
import 'editor_document.dart';
import 'editor_menus.dart';
import 'editor_settings.dart';
import 'editor_theme.dart';
import 'editor_toolbar.dart';
import 'editor_zoom.dart';
import 'find_panel.dart';
import 'find_range_highlight.dart';
import 'folder_search_panel.dart';
import '../explorer/folder_sidebar.dart';
import 'bookmark_margin.dart';
import 'bracket_highlight.dart';
import 'editor_shortcuts.dart';
import 'command_palette.dart';
import '../l10n/app_localizations_en.dart';
import 'edit_ops.dart';
import '../core/text/formatters.dart';
import '../core/search/folder_search.dart';
import 'folding.dart';
import 'go_to_line.dart';
import 'hash_dialog.dart';
import 'indent_guides.dart';
import 'session_keeper.dart';
import 'status_bar.dart';
import 'word_complete.dart';
import 'compare_data.dart';
import 'compare_picker.dart';
import 'encoding_picker.dart';
import 'shortcut_list.dart';
import 'whitespace_marks.dart';
import 'workspace.dart';
import '../viewers/viewer.dart';
import '../viewers/viewer_pane.dart';
import '../theme/app_icons.dart';

typedef PickOpenPath = Future<String?> Function();
/// 저장 창: 제안하는 이름과 "파일 형식" 목록을 받아, 고른 경로와 형식을 돌려준다.
typedef PickSavePath = Future<FileSaveLocation?> Function(String suggestedName, List<XTypeGroup> types);
typedef ReadClipboard = Future<String?> Function();
typedef PickFolder = Future<String?> Function(String? initialDirectory);

Future<String?> _pickOpen() async => (await openFile())?.path;

Future<FileSaveLocation?> _pickSave(String suggestedName, List<XTypeGroup> types) => getSaveLocation(
  suggestedName: suggestedName,
  // macOS 저장 창은 이름의 확장자를 그대로 지킨다. 형식을 넘기면 그 확장자만 허용하게 될 수 있어 넘기지 않는다.
  acceptedTypeGroups: Platform.isMacOS ? const [] : types,
);

Future<String?> _pickFolder(String? initialDirectory) => getDirectoryPath(initialDirectory: initialDirectory);

Future<String?> _readClipboard() async => (await Clipboard.getData(Clipboard.kTextPlain))?.text;

enum _Unsaved { save, discard, cancel }

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.workspace,
    required this.onAbout,
    this.pickOpen = _pickOpen,
    this.pickSave = _pickSave,
    this.readClipboard = _readClipboard,
    this.pickFolder = _pickFolder,
    this.restoreReport,
    this.openRequests,
    this.bringToFront,
    this.fullScreen,
    this.autoSaveDelay = const Duration(seconds: 3),
    this.menuHub,
    this.diskCheckInterval = const Duration(seconds: 2),
    this.pendingSaveCopies = const [],
    this.launch = launchFirst,
  });

  final Workspace workspace;
  final VoidCallback onAbout;
  final PickOpenPath pickOpen;
  final PickSavePath pickSave;
  final ReadClipboard readClipboard;
  final PickFolder pickFolder;

  /// 시작 때 세션에서 되살린 결과. 알릴 것이 있으면 첫 화면에서 한 번 알린다.
  final RestoreReport? restoreReport;

  /// OS 가 보낸 파일 열기 요청 (Finder, 연결 프로그램, 둘째 실행). 없으면 받지 않는다 (시험).
  final OpenRequests? openRequests;

  /// 요청을 받았을 때 창을 앞으로 (데스크톱).
  final Future<void> Function()? bringToFront;

  /// 전체 화면 (V-13). 없으면 쓸 수 없다 (시험).
  final FullScreenController? fullScreen;

  /// 자동 저장(F-12)을 켰을 때, 입력이 이만큼 멈추면 저장한다.
  final Duration autoSaveDelay;

  /// macOS 메뉴 막대에 지금 동작을 올리는 곳 (O-07).
  final EditorMenuHub? menuHub;

  /// 열린 파일이 앱 밖에서 바뀌었는지 보는 간격 (F-06). null 이면 창에 돌아올 때만 본다.
  final Duration? diskCheckInterval;

  /// 지난 실행에서 저장하다 꺼져 남은 원본 복사본 (safe_write.dart). 시작할 때 하나씩 알린다.
  final List<PendingSaveCopy> pendingSaveCopies;

  /// 파일 관리자·터미널 띄우기 (O-06). 시험은 가짜로.
  final Launcher launch;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> implements EditorCommandHost {
  Workspace get _ws => widget.workspace;
  AppLocalizations get _l10n => AppLocalizations.of(context);

  // ── 동작 ──────────────────────────────────────────────

  bool _dragging = false;

  /// 폴더에서 찾기 (Q-06). 닫아도 검색어·결과는 남는다.
  final _folderSearch = FolderSearchController();
  bool _folderSearchOpen = false;

  @override
  void initState() {
    super.initState();
    widget.openRequests?.attach(_onOpenRequest);
    _folderSearch.attach(_ws, _title);
    _ws.addListener(_publishMenus);
    _ws.recent?.addListener(_publishMenus);
    widget.fullScreen?.addListener(_fullScreenChanged);
    _autoSaver = AutoSaver(
      workspace: _ws,
      delay: widget.autoSaveDelay,
      enabled: () => mounted && (_editorSettings?.autoSave ?? false),
      onProblem: _autoSaveFailed,
    );
    _publishMenus();
    // 앱 밖의 변경: 창에 돌아올 때 바로, 그리고 몇 초마다 (stat 만 하므로 가볍다).
    _lifecycle = AppLifecycleListener(
      // 창을 벗어나면 바로 자동 저장한다 (F-12).
      onInactive: () => unawaited(_autoSaver.flush()),
      onResume: () {
        _ws.checkDisk();
        // 앱 밖에서 파일이 생기거나 지워졌을 수 있다.
        if (_ws.sidebar.visible) _ws.sidebar.refresh();
      },
    );
    if (widget.diskCheckInterval case final interval?) {
      _diskTimer = Timer.periodic(interval, (_) => _ws.checkDisk());
    }
    if (widget.pendingSaveCopies.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askAboutSaveCopies());
    }
    final report = widget.restoreReport;
    if (report != null && report.worthTelling) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _snack(
          [
            if (report.unsaved > 0) _l10n.restoredUnsaved(report.unsaved),
            if (report.changedOnDisk > 0) _l10n.restoredChangedOnDisk(report.changedOnDisk),
            if (report.missing > 0) _l10n.restoredMissing(report.missing),
          ].join(' '),
        );
      });
    }
  }

  Future<void> _open() async {
    final path = await widget.pickOpen();
    if (path == null || !mounted) return;
    await _openPath(path);
  }

  /// 끌어다 놓은 것을 연다. 폴더는 폴더 사이드바(F-09, M2) 전까지 건너뛰고 알린다.
  Timer? _diskTimer;
  late final AppLifecycleListener _lifecycle;
  late final AutoSaver _autoSaver;
  EditorSettings? _editorSettings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 설정이 바뀔 때마다 온다: 자동 저장을 켜면 이미 고친 문서도 저장한다.
    final settings = EditorSettingsScope.maybeOf(context);
    final turnedOn = (settings?.autoSave ?? false) && !_autoSaveWasOn;
    _editorSettings = settings;
    _autoSaveWasOn = settings?.autoSave ?? false;
    if (turnedOn) _autoSaver.scheduleAll();
  }

  bool _autoSaveWasOn = false;

  void _autoSaveFailed(EditorDocument doc, Object cause) {
    if (!mounted) return;
    if (cause is Unencodable) {
      _error(
        _l10n.saveUnencodable(cause.character, doc.format.encodingLabel, cause.line + 1, cause.column + 1),
        null,
      );
    } else {
      final inner = cause is SaveException ? cause.cause : cause;
      _error(_l10n.autoSaveFailed(_title(doc), _describe(inner)), inner);
    }
  }

  void _fullScreenChanged() {
    if (!mounted) return;
    setState(() {});
    if (widget.fullScreen?.value ?? false) {
      _snack(_mac ? _l10n.fullScreenHintMac : _l10n.fullScreenHint);
    }
  }

  /// 저장하다 꺼져 남은 복사본을 하나씩 묻는다: 새 탭으로 열기 / 나중에 / 지우기.
  Future<void> _askAboutSaveCopies() async {
    for (final copy in widget.pendingSaveCopies) {
      if (!mounted) return;
      final choice = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: Text(_l10n.saveCopyTitle),
          content: Text(_l10n.saveCopyBody(copy.originalPath), style: AppFonts.userContent),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(_l10n.saveCopyDiscard),
            ),
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context, 'later'),
              child: Text(_l10n.saveCopyLater),
            ),
            FilledButton(onPressed: () => Navigator.pop(context, 'open'), child: Text(_l10n.saveCopyOpen)),
          ],
        ),
      );
      try {
        if (choice == 'open') {
          await _ws.openSaveCopy(copy);
          await _ws.copies.discard(copy); // 글은 이제 탭에 있고, 백업이 지킨다.
        } else if (choice == 'discard') {
          await _ws.copies.discard(copy);
        }
      } on FileSystemException catch (e) {
        if (mounted) _error(_l10n.openFailed(_describe(e)), e);
      }
    }
  }

  @override
  void dispose() {
    widget.openRequests?.detach();
    _diskTimer?.cancel();
    _lifecycle.dispose();
    _autoSaver.dispose();
    widget.fullScreen?.removeListener(_fullScreenChanged);
    _ws.removeListener(_publishMenus);
    _ws.recent?.removeListener(_publishMenus);
    _folderSearch.dispose();
    super.dispose();
  }

  Future<void> _onDrop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    await _openAll([for (final item in details.files) (path: item.path, folder: item is DropItemDirectory)]);
  }

  /// OS 가 보낸 요청: 끌어다 놓기와 같게 열고, 창을 앞으로 가져온다. 명령줄의 `파일:줄:열`(O-04)은 그 자리로 간다.
  Future<void> _onOpenRequest(List<String> args) async {
    for (final target in args.map(OpenTarget.parse)) {
      if (!mounted) return;
      // 명령줄의 경로는 상대 경로이거나 `/` 가 섞여 올 수 있다. 세션·최근 파일에 남기 전에 맞춘다.
      final path = canonicalPath(target.path);
      final line = target.line;
      if (line == null) {
        await _openAll([(path: path, folder: false)]);
        continue;
      }
      await _openPath(path);
      final doc = _ws.active;
      final opened = doc?.path;
      if (!mounted || doc == null || opened == null || !samePath(opened, path)) continue;
      _selectAt(doc, line - 1, (target.column ?? 1) - 1, 0);
    }
    await widget.bringToFront?.call();
  }

  /// 여러 파일을 차례로 연다. 폴더는 폴더 사이드바(F-09)에 연다 (여럿이면 마지막 것).
  Future<void> _openAll(List<({String path, bool folder})> items) async {
    for (final item in items) {
      if (item.folder || await FileSystemEntity.isDirectory(item.path)) {
        _ws.sidebar.open(item.path);
        continue;
      }
      if (!mounted) return;
      await _openPath(item.path);
    }
  }

  Future<void> _openPath(String path) async {
    try {
      final doc = await _ws.open(path);
      // Hex 로 연 바이너리는 보이는 그대로라 알리지 않는다.
      final notice = doc.hex ? null : switch (doc.readOnly) {
        ReadOnlyReason.binary => _l10n.readOnlyBinary,
        ReadOnlyReason.undecodable => _l10n.readOnlyUndecodable,
        ReadOnlyReason.lineTooLong => _l10n.readOnlyLineTooLong,
        ReadOnlyReason.tooLarge => _l10n.readOnlyTooLarge,
        ReadOnlyReason.noPermission => _l10n.readOnlyNoPermission,
        ReadOnlyReason.locked || ReadOnlyReason.image || null => null,
      };
      if (notice != null && mounted) _snack(notice);
    } on FileSystemException catch (e) {
      if (mounted) _error(_l10n.openFailed(_describe(e)), e);
    }
  }

  void _newFile() => _ws.newFile();

  Future<void> _fromClipboard() async {
    final text = await widget.readClipboard();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _snack(_l10n.clipboardEmpty);
      return;
    }
    _ws.fromClipboard(text);
  }

  /// 저장했으면 true.
  Future<bool> _save(EditorDocument doc, {bool saveAs = false}) async {
    if (doc.viewOnly) return false; // 그림은 저장하지 않는다 (글이 없다).
    // 바이너리를 글로 본 것은 같은 이름이든 다른 이름이든 쓰면 쓸 수 없는 파일이 된다.
    if (doc.readOnly == ReadOnlyReason.binary) {
      _error(_l10n.saveLossy(_title(doc)), null);
      return false;
    }
    // 일부 바이트만 읽지 못한 글: 원본은 덮어쓰지 않고, 알린 뒤 새 파일로는 저장한다.
    final original = doc.readOnly == ReadOnlyReason.undecodable ? doc.path : null;
    if (original != null && !await _confirmReplaced(doc)) return false;
    if (!mounted) return false;
    if (original == null && !saveAs && doc.external == ExternalChange.modified && !await _confirmOverwrite()) {
      return false;
    }
    var path = doc.path;
    if (path == null || saveAs || original != null) {
      // 다른 곳에 저장하려는 동안 원래 파일에 자동 저장하지 않는다.
      path = await _autoSaver.hold(doc, () => _pickTarget(doc.fileName ?? '${_title(doc)}.txt'));
      if (path == null || !mounted) return false;
      if (original != null && samePath(path, original)) {
        _error(_l10n.saveLossyOriginal, null);
        return false;
      }
    }
    try {
      final result = await _ws.save(doc, path: path);
      if (!mounted) return false;
      switch (result) {
        case Saved():
          // 새 파일이면 사이드바에 보이게.
          if (_ws.sidebar.visible) _ws.sidebar.refresh();
          return true;
        case Unencodable(:final character, :final line, :final column):
          _error(_l10n.saveUnencodable(character, doc.format.encodingLabel, line + 1, column + 1), null);
          return false;
      }
    } on SaveException catch (e) {
      if (!mounted) return false;
      if (isPermissionDenied(e.cause)) {
        // 쓰기 권한이 없다 (F-08): 다른 이름으로 저장하게 한다.
        _actionSnack(
          _l10n.saveDenied(path.split(RegExp(r'[/\\]')).last),
          _l10n.menuSaveAs,
          () => unawaited(_save(doc, saveAs: true)),
        );
        return false;
      }
      _error(_l10n.saveFailed(_describe(e.cause)), e);
      return false;
    }
  }

  /// 읽지 못한 바이트가 대체 글자로 바뀐 채 저장된다고 알린다. 기본 포커스는 취소.
  Future<bool> _confirmReplaced(EditorDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.saveReplacedTitle),
        content: Text(_l10n.saveReplacedBody(_title(doc))),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(_l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_l10n.menuSaveAs)),
        ],
      ),
    );
    return ok ?? false;
  }

  /// 저장 창에서 저장할 곳을 고른다. 그만두면 null.
  Future<String?> _pickTarget(String suggestedName) async {
    final picked = await widget.pickSave(
      suggestedName,
      saveTypeGroups(
        suggestedName,
        textLabel: _l10n.saveTypeText,
        otherLabel: (e) => _l10n.saveTypeOther(e.toUpperCase(), e),
        allLabel: _l10n.saveTypeAll,
      ),
    );
    if (picked == null || !mounted) return null;
    final path = completeSavePath(picked.path, picked.activeFilter, suggestedName);
    // 확장자를 붙인 이름은 저장 창이 확인하지 않은 이름이다: 이미 있으면 묻는다.
    if (path != picked.path && File(path).existsSync()) {
      final name = path.split(RegExp(r'[/\\]')).last;
      if (!await _confirmOverwrite(title: _l10n.overwriteExistsTitle, body: _l10n.overwriteExistsBody(name))) {
        return null;
      }
    }
    return path;
  }

  /// 앱 밖에서 바뀐 파일(또는 [title]·[body] 가 말하는 파일)을 내 글로 덮어쓸지. 기본 포커스는 취소.
  Future<bool> _confirmOverwrite({String? title, String? body}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title ?? _l10n.overwriteTitle),
        content: Text(body ?? _l10n.overwriteBody),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(_l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l10n.overwriteConfirm),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _reopenClosed() async {
    try {
      await _ws.reopenClosed();
    } on FileSystemException catch (e) {
      if (mounted) _error(_l10n.openFailed(_describe(e)), e);
    }
  }

  /// 닫았으면 true. 고친 문서는 먼저 묻는다.
  Future<bool> _close(EditorDocument doc) async {
    // 묻는 동안 자동 저장이 대신 저장하지 않게: "저장 안 함"이 그대로 지켜진다.
    return _autoSaver.hold(doc, () async {
      if (doc.dirty) {
        final answer = await _askUnsaved(doc);
        if (answer == _Unsaved.cancel || !mounted) return false;
        if (answer == _Unsaved.save && !await _save(doc)) return false;
      }
      _ws.close(doc);
      return true;
    });
  }

  /// 수정한 문서를 탭 순서대로 모두 저장한다 (F-01). 이름이 없는 문서는 저장 창을 띄우고, 거기서 그만두거나
  /// 저장하지 못하면 거기서 멈춰 그 탭을 보인다. 원본을 잃는 문서([EditorDocument.lossy])는 건너뛴다.
  Future<void> _saveAll() async {
    final before = _ws.active;
    for (final doc in [..._ws.documents]) {
      if (!mounted) return;
      if (!doc.dirty || doc.viewOnly || doc.lossy || !_ws.documents.contains(doc)) continue;
      // 묻는 창이 뜨는 문서는 어느 것인지 보이게 그 탭을 먼저 연다.
      if (doc.path == null || doc.external == ExternalChange.modified) _ws.activateDocument(doc);
      if (!await _save(doc)) {
        if (mounted && _ws.documents.contains(doc)) _ws.activateDocument(doc);
        return;
      }
    }
    if (mounted && before != null && _ws.documents.contains(before)) _ws.activateDocument(before);
  }

  /// [keep] 과 같은 화면의 다른 탭을 모두 닫는다 (F-02). 고친 문서마다 묻고, 취소하면 거기서 멈춘다.
  Future<void> _closeOthers(EditorDocument keep) async {
    _ws.activateDocument(keep);
    for (final doc in [..._ws.documentsIn(_ws.focusedPane)]) {
      if (!mounted) return;
      if (identical(doc, keep) || !_ws.documents.contains(doc)) continue;
      if (doc.dirty) _ws.activateDocument(doc);
      if (!await _close(doc)) return;
    }
    if (mounted && _ws.documents.contains(keep)) _ws.activateDocument(keep);
  }

  Future<_Unsaved> _askUnsaved(EditorDocument doc) async {
    final answer = await showDialog<_Unsaved>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.unsavedTitle),
        content: Text(_l10n.unsavedBody(_title(doc))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, _Unsaved.discard), child: Text(_l10n.unsavedDiscard)),
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, _Unsaved.cancel),
            child: Text(_l10n.commonCancel),
          ),
          FilledButton(onPressed: () => Navigator.pop(context, _Unsaved.save), child: Text(_l10n.actionSave)),
        ],
      ),
    );
    return answer ?? _Unsaved.cancel;
  }

  // ── 알림 ──────────────────────────────────────────────

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 4)));
  }

  /// ui-ux.md §6: 오류는 스낵바로, 원문을 복사할 수 있게.
  void _error(String message, Object? cause) => _actionSnack(
    message,
    _l10n.commonCopy,
    () => Clipboard.setData(ClipboardData(text: cause == null ? message : '$message\n$cause')),
  );

  /// 단추와 닫기 단추가 있는 알림. `SnackBar.action` 을 쓰면 누를 때까지 사라지지 않고,
  /// `showCloseIcon` 은 Material 아이콘을 그려서 둘 다 본문에 직접 둔다.
  void _actionSnack(String message, String label, VoidCallback onPressed) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Row(
            children: [
              Expanded(child: Text(message)),
              TextButton(
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  onPressed();
                },
                child: Text(label),
              ),
              IconButton(
                key: const ValueKey('snack-close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const AppIcon(AppIcons.x, size: 16),
                onPressed: messenger.hideCurrentSnackBar,
              ),
            ],
          ),
        ),
      );
  }

  String _describe(Object e) => e is FileSystemException ? (e.osError?.message ?? e.message) : '$e';

  String _title(EditorDocument doc) =>
      doc.compare?.title ?? doc.fileName ?? _l10n.untitledName(doc.untitledNumber ?? 0);

  // ── 화면 ──────────────────────────────────────────────

  (String?, bool)? _windowTitle;

  /// 창 제목(작업 표시줄·Alt+Tab)을 보고 있는 파일에 맞춘다. 바뀔 때만 보낸다.
  void _syncWindowTitle() {
    final doc = _ws.active;
    final next = (doc == null ? null : _title(doc), doc?.dirty ?? false);
    if (next == _windowTitle) return;
    _windowTitle = next;
    unawaited(setWindowTitle(file: next.$1, dirty: next.$2));
  }

  // ── 명령 (editor_commands.dart) ──────────────────────

  @override
  Workspace get workspace => _ws;
  @override
  void newFile() => _newFile();
  @override
  void open() => unawaited(_open());
  @override
  void importClipboard() => unawaited(_fromClipboard());
  @override
  void reopenClosed() => unawaited(_reopenClosed());
  @override
  void save(EditorDocument doc, {bool saveAs = false}) => unawaited(_save(doc, saveAs: saveAs));
  @override
  void close(EditorDocument doc) => unawaited(_close(doc));
  @override
  void goToLine(EditorDocument doc) => unawaited(_goToLine(doc));
  @override
  void zoomIn() => _zoom((s) => s.zoomIn());

  @override
  void saveAll() => unawaited(_saveAll());

  @override
  void closeOthers(EditorDocument keep) => unawaited(_closeOthers(keep));

  @override
  void toggleWordWrap() => _zoom((s) => s.setWordWrap(!s.wordWrap));

  @override
  bool get canFullScreen => widget.fullScreen != null;

  @override
  void toggleFullScreen() => unawaited(widget.fullScreen?.toggle() ?? Future<void>.value());

  @override
  void convert(EditorDocument doc, TextConversion conversion) {
    try {
      if (!convertSelectionIn(doc, conversion)) _snack(_l10n.convertNeedsSelection);
    } on ConversionException catch (e) {
      _snack(switch (e.problem) {
        ConversionProblem.notBase64 => _l10n.convertNotBase64,
        ConversionProblem.notUtf8 => _l10n.convertNotUtf8,
        ConversionProblem.notUrl => _l10n.convertNotUrl,
        ConversionProblem.notTimestamp => _l10n.convertNotTimestamp,
        ConversionProblem.notDate => _l10n.convertNotDate,
      });
    }
  }

  @override
  void showHashes(EditorDocument doc) {
    final selected = selectedTextOf(doc);
    unawaited(
      showHashDialog(context, selected.isEmpty ? doc.controller.text : selected, selection: selected.isNotEmpty),
    );
  }

  @override
  void toggleWhitespace() => _zoom((s) => s.setShowWhitespace(!s.showWhitespace));

  @override
  void toggleLineEnds() => _zoom((s) => s.setShowLineEnds(!s.showLineEnds));
  @override
  void zoomOut() => _zoom((s) => s.zoomOut());
  @override
  void zoomReset() => _zoom((s) => s.resetZoom());
  @override
  void openSettings() => unawaited(showSettingsDialog(context));
  @override
  void findInFolder() {
    final doc = _ws.active;
    _folderSearch.prefill(
      // 사이드바에 연 폴더, 없으면 지금 문서의 폴더.
      fallbackFolder: _ws.sidebar.folder ?? (doc?.path == null ? null : File(doc!.path!).parent.path),
      selection: doc?.controller.selectedText,
    );
    setState(() => _folderSearchOpen = true);
    // 이미 열려 있으면 autofocus 가 다시 일하지 않는다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _folderSearch.queryFocus.requestFocus());
  }

  /// 모두 바꾸기: 열린 문서와 디스크 파일이 각각 어떻게 되는지 알리고 확인을 받는다. 끝나면 다시 찾아 남은 것을 보인다.
  Future<void> _replaceAllInFolder() async {
    final files = _folderSearch.files;
    final open = files.where((f) => _folderSearch.documentOf(f) != null).length;
    final disk = files.length - open;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.folderReplaceConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_l10n.folderReplaceConfirmBody(files.length, _folderSearch.matchCount)),
            if (open > 0) ...[const SizedBox(height: AppSpacing.sm), Text(_l10n.folderReplaceConfirmOpen(open))],
            if (disk > 0) ...[const SizedBox(height: AppSpacing.sm), Text(_l10n.folderReplaceConfirmDisk(disk))],
          ],
        ),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(_l10n.commonCancel)),
          FilledButton(
            key: const ValueKey('folder-replace-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l10n.folderReplaceConfirmAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final summary = await _folderSearch.replaceAll();
    if (!mounted) return;
    _snack(
      [
        _l10n.folderReplaceDone(summary.count, summary.files),
        if (summary.anySkipped) _l10n.folderReplaceSkipped(summary.changed, summary.unencodable, summary.failed),
      ].join('  ·  '),
    );
    await _folderSearch.start();
  }

  @override
  void formatDocument(EditorDocument doc, {bool compact = false}) {
    final failure = formatIn(doc, compact: compact);
    doc.focusNode.requestFocus();
    if (failure == null) return;
    final e = failure.error;
    final why = switch (e.kind) {
      FormatErrorKind.unexpected => _l10n.formatUnexpected(e.found),
      FormatErrorKind.unexpectedEnd => _l10n.formatUnexpectedEnd,
      FormatErrorKind.mismatchedTag => _l10n.formatMismatchedTag(e.found, e.expected),
    };
    _snack(_l10n.formatFailed(failure.line + 1, failure.column + 1, why));
  }

  @override
  void openCommandPalette() => unawaited(_palette(commandMode: true));

  @override
  void quickOpen() => unawaited(_palette(commandMode: false));

  Future<void> _palette({required bool commandMode}) async {
    final l10n = _l10n;
    final english = AppLocalizationsEn();
    await showCommandPalette(
      context,
      commandMode: commandMode,
      commands: () => [
        for (final c in editorCommands(this).all)
          if (c.enabled && c.id != CommandIds.commandPalette && c.id != CommandIds.quickOpen)
            PaletteItem(
              id: c.id,
              title: c.label(l10n),
              shortcut: c.primaryKey(mac: _mac)?.label(mac: _mac),
              alsoMatch: [c.label(english), c.id],
              run: c.run,
            ),
      ],
      files: () {
        final open = _ws.documents;
        final openPaths = {for (final d in open) d.path};
        String folderOf(String p) => File(p).parent.path;
        return [
          for (final d in open)
            PaletteItem(
              id: d.path ?? d.id,
              title: _title(d),
              detail: d.path == null ? l10n.paletteOpenTab : '${l10n.paletteOpenTab} · ${folderOf(d.path!)}',
              alsoMatch: [?d.path],
              run: () {
                final i = _ws.documents.indexOf(d);
                if (i >= 0) _ws.activate(i);
                d.focusNode.requestFocus();
              },
            ),
          for (final p in _ws.recent?.paths ?? const <String>[])
            if (!openPaths.contains(p))
              PaletteItem(
                id: p,
                title: File(p).uri.pathSegments.last,
                detail: folderOf(p),
                alsoMatch: [p],
                run: () => unawaited(_openPath(p)),
              ),
        ];
      },
    );
  }

  @override
  void copyBookmarkedLines(EditorDocument doc) {
    if (doc.bookmarks.isEmpty) return;
    final text = bookmarkedText(doc);
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    _snack(_l10n.bookmarksCopied(doc.bookmarks.length));
  }

  @override
  void revealInFolder(EditorDocument doc) {
    final path = doc.path;
    if (path != null) unawaited(_launch(revealSpecs(path, HostOs.current)));
  }

  @override
  void copyPath(EditorDocument doc) {
    final path = doc.path;
    if (path == null) return;
    unawaited(Clipboard.setData(ClipboardData(text: path)));
    _snack(_l10n.pathCopied);
  }

  @override
  void openTerminal() {
    final path = _ws.active?.path;
    final dir = path != null ? File(path).parent.path : _ws.sidebar.folder;
    if (dir != null) unawaited(_launch(terminalSpecs(dir, HostOs.current)));
  }

  Future<void> _launch(List<LaunchSpec> candidates) async {
    final ok = await widget.launch(candidates);
    if (!ok && mounted) _snack(_l10n.launchFailed(candidates.first.executable));
  }

  @override
  void showShortcuts() => unawaited(showShortcutList(context, editorCommands(this), mac: _mac));

  /// 탭을 오른쪽 단추로 눌렀다: 그 탭을 보이고 탭 메뉴 (Notepad++ 의 탭 메뉴처럼).
  Future<void> _tabMenu(EditorDocument doc, Offset globalPosition) async {
    _ws.activateDocument(doc);
    final commands = editorCommands(this);
    final ids = [
      CommandIds.save,
      CommandIds.saveAs,
      CommandIds.saveAll,
      CommandIds.copyPath,
      CommandIds.revealInFolder,
      CommandIds.openTerminal,
      CommandIds.moveToOtherPane,
      CommandIds.closeTab,
      CommandIds.closeOtherTabs,
    ];
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final chosen = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(globalPosition & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        for (final id in ids)
          PopupMenuItem(
            key: ValueKey('tab-menu-$id'),
            value: id,
            enabled: commands[id].enabled,
            height: 36,
            child: Text(commands[id].label(_l10n)),
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    // 메뉴가 떠 있는 동안 상태가 바뀌었을 수 있다: 다시 만든 명령으로.
    final command = editorCommands(this)[chosen];
    if (command.enabled) command.run();
  }

  @override
  void moveToOtherPane() {
    final doc = _ws.active;
    if (doc == null || !_ws.canMoveToOtherPane) return;
    _ws.moveToOtherPane(doc);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_ws.documents.contains(doc)) doc.focusNode.requestFocus();
    });
  }

  @override
  void reopenAs(EditorDocument doc, {required bool hex}) => unawaited(_reopenAs(doc, hex: hex));

  Future<void> _reopenAs(EditorDocument doc, {required bool hex}) async {
    try {
      final next = await _ws.reopenAs(doc, hex: hex);
      if (!hex && next.readOnly == ReadOnlyReason.binary && mounted) _snack(_l10n.readOnlyBinary);
    } on FileSystemException catch (e) {
      if (mounted) _error(_l10n.openFailed(_describe(e)), e);
    }
  }

  @override
  void compareWith(EditorDocument doc) => unawaited(_compare(doc));

  /// 비교할 다른 쪽을 고르고 비교 탭을 연다 (W-07).
  Future<void> _compare(EditorDocument doc) async {
    final others = [
      for (final d in _ws.documents)
        if (!identical(d, doc) && !d.viewOnly) d,
    ];
    final choice = await showComparePicker(context, current: doc, others: others, titleOf: _title);
    if (choice == null || !mounted) return;
    final left = _sideOf(doc);
    final CompareSide right;
    try {
      switch (choice) {
        case CompareWithTab(:final document):
          right = _sideOf(document);
        case CompareWithSaved():
          right = await _diskSide(doc.path!, saved: true);
        case CompareWithFile():
          final path = await widget.pickOpen();
          if (path == null || !mounted) return;
          right = await _diskSide(path);
      }
    } on FileSystemException catch (e) {
      if (mounted) _error(_l10n.openFailed(_describe(e)), e);
      return;
    }
    if (!mounted) return;
    _ws.openCompare(CompareData(left, right, reload: _reloadSides));
  }

  CompareSide _sideOf(EditorDocument d) =>
      CompareSide(title: _title(d), text: d.controller.text, path: d.path, documentId: d.id);

  Future<CompareSide> _diskSide(String path, {bool saved = false}) async {
    final loaded = await readDocument(path, defaultLineEnding: _ws.defaultFormat.lineEnding);
    final name = path.split(RegExp(r'[/\\]')).last;
    return CompareSide(title: saved ? _l10n.compareSavedTitle(name) : name, text: loaded.text, path: path);
  }

  /// 다시 비교: 그 탭이 아직 열려 있으면 지금 글, 아니면 디스크 (디스크에서 가져온 쪽은 늘 디스크).
  Future<(CompareSide, CompareSide)> _reloadSides(CompareSide left, CompareSide right) async {
    Future<CompareSide> again(CompareSide s) async {
      final id = s.documentId;
      if (id != null) {
        for (final d in _ws.documents) {
          if (d.id == id) return _sideOf(d);
        }
      }
      final path = s.path;
      if (path == null) return s; // 닫힌 이름 없는 탭: 마지막 글 그대로
      try {
        final fresh = await _diskSide(path);
        return CompareSide(title: s.title, text: fresh.text, path: path);
      } on FileSystemException {
        return s;
      }
    }

    return (await again(left), await again(right));
  }

  @override
  void focusOtherPane() {
    if (!_ws.isSplit) return;
    final doc = _ws.activeIn(1 - _ws.focusedPane);
    if (doc == null) return;
    _ws.activateDocument(doc);
    doc.focusNode.requestFocus();
  }

  @override
  void openFolder() => unawaited(_pickSidebarFolder());

  @override
  void toggleSidebar() => _ws.sidebar.toggle();

  Future<void> _pickSidebarFolder() async {
    final picked = await widget.pickFolder(_ws.sidebar.folder);
    if (picked != null) _ws.sidebar.open(picked);
  }

  void _closeFolderSearch() {
    setState(() => _folderSearchOpen = false);
    _ws.active?.focusNode.requestFocus();
  }

  /// 결과 줄을 눌렀다: 파일을 열고(열려 있으면 그 탭으로) 일치를 선택해 보인다.
  Future<void> _openAt(FileHits file, int line, int column, int length) async {
    final open = _folderSearch.documentOf(file);
    if (open != null) {
      _ws.activate(_ws.documents.indexOf(open));
    } else if (file.path.isNotEmpty) {
      await _openPath(file.path);
    } else {
      return; // 찾은 뒤 닫힌 이름 없는 문서
    }
    if (!mounted) return;
    final doc = _ws.active;
    if (doc == null) return;
    final opened = doc.path;
    if (open != null ? doc != open : opened == null || !samePath(opened, file.path)) return;
    _selectAt(doc, line, column, length);
  }

  /// [line]·[column] (0부터)에서 [length] 글자를 고르고 보이게 한다. 범위 밖이면 끝으로. 접힌 곳은 편다.
  void _selectAt(EditorDocument doc, int line, int column, int length) {
    final c = doc.controller;
    final l = revealLine(c, doc.chunks, line.clamp(0, c.codeLines.lineCount - 1)).clamp(0, c.codeLines.length - 1);
    final start = column.clamp(0, c.codeLines[l].length);
    final end = (start + length).clamp(start, c.codeLines[l].length);
    c.selection = CodeLineSelection(baseIndex: l, baseOffset: start, extentIndex: l, extentOffset: end);
    // 막 연 탭이면 편집기가 아직 없다: 처음 그릴 때 커서 줄을 가운데로 (스크롤 복원 대신).
    doc.restoreTopLine = null;
    doc.revealCursor = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => c.makeCursorCenterIfInvisible());
  }

  static bool get _mac => defaultTargetPlatform == TargetPlatform.macOS;

  bool get _fullScreen => widget.fullScreen?.value ?? false;

  /// 지금 할 수 있는 명령을 메뉴 막대에 올린다. 탭·문서·최근 파일이 바뀔 때마다 부른다.
  void _publishMenus() {
    final hub = widget.menuHub;
    if (hub == null) return;
    final state = EditorMenuState(
      commands: editorCommands(this),
      recent: _ws.recent?.paths ?? const [],
      openRecent: _openPath,
    );
    // 화면을 그리는 중에 다른 위젯(메뉴 막대)을 다시 그리게 하지 않는다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) hub.value = state;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _ws,
      builder: (context, _) {
        _syncWindowTitle();
        final commands = editorCommands(this);
        String tip(String id) => commands.tooltip(id, _l10n, mac: _mac);
        return CallbackShortcuts(
          bindings: commands.shortcuts(mac: _mac),
          child: Focus(
            autofocus: true,
            child: DropTarget(
              onDragEntered: (_) => setState(() => _dragging = true),
              onDragExited: (_) => setState(() => _dragging = false),
              onDragDone: _onDrop,
              child: Stack(
                children: [
                  Scaffold(
                    // 전체 화면(V-13)에서는 앱 바·도구 줄·상태 줄을 숨긴다.
                    appBar: _fullScreen ? null : AppBar(
                      title: AppBarTitle(
                        file: _ws.active == null ? null : _title(_ws.active!),
                        path: _ws.active?.path,
                        dirty: _ws.active?.dirty ?? false,
                      ),
                      actions: [
                        if (!_ws.isEmpty) ...[
                          _openButton(tip(CommandIds.open)),
                          IconButton(
                            tooltip: tip(CommandIds.newFile),
                            icon: const AppIcon(AppIcons.filePlus),
                            onPressed: _newFile,
                          ),
                          IconButton(
                            tooltip: tip(CommandIds.importClipboard),
                            icon: const AppIcon(AppIcons.clipboardText),
                            onPressed: _fromClipboard,
                          ),
                          IconButton(
                            tooltip: tip(CommandIds.find),
                            icon: const AppIcon(AppIcons.magnifyingGlass),
                            onPressed: () => _ws.active?.find.findMode(),
                          ),
                          IconButton(
                            key: const ValueKey('folder-search-button'),
                            tooltip: tip(CommandIds.findInFolder),
                            icon: const AppIcon(AppIcons.listMagnifyingGlass),
                            onPressed: findInFolder,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        IconButton(
                          tooltip: tip(CommandIds.settings),
                          icon: const AppIcon(AppIcons.gear),
                          onPressed: () => showSettingsDialog(context),
                        ),
                        IconButton(
                          tooltip: _l10n.aboutTooltip,
                          icon: const AppIcon(AppIcons.info),
                          onPressed: widget.onAbout,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                    ),
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          // 폴더 사이드바(F-09)는 왼쪽, 편집 영역과 폴더 찾기 패널은 오른쪽, 상태 줄은 맨 아래 전체 폭.
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_ws.sidebar.visible)
                                FolderSidebar(
                                  state: _ws.sidebar,
                                  activePath: _ws.active?.path,
                                  onOpenFile: (path) => unawaited(_openPath(path)),
                                  onOpenFolder: () => unawaited(_pickSidebarFolder()),
                                ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(child: _ws.isEmpty ? _startView(context) : _editorView(context)),
                                    if (_folderSearchOpen)
                                      FolderSearchPanel(
                                        controller: _folderSearch,
                                        onOpen: (file, line, column, length) =>
                                            unawaited(_openAt(file, line, column, length)),
                                        onReplaceAll: () => unawaited(_replaceAllInFolder()),
                                        onClose: _closeFolderSearch,
                                        onPickFolder: () => widget.pickFolder(
                                          _folderSearch.folder.text.isEmpty ? null : _folderSearch.folder.text,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        // 그림은 줄·인코딩이 없다: 크기·배율은 뷰어가 보인다.
                        if (_ws.active case final doc? when !doc.viewOnly && !_fullScreen) _statusBar(doc),
                      ],
                    ),
                  ),
                  if (_fullScreen)
                    Positioned(
                      right: AppSpacing.md,
                      bottom: AppSpacing.md,
                      child: Material(
                        type: MaterialType.transparency,
                        child: IconButton.filledTonal(
                          key: const ValueKey('exit-full-screen'),
                          tooltip: _l10n.fullScreenExit,
                          icon: const AppIcon(AppIcons.x),
                          onPressed: toggleFullScreen,
                        ),
                      ),
                    ),
                  if (_dragging) const Positioned.fill(child: _DropOverlay()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _startView(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dropZone(theme, scheme),
            if (_ws.recent != null)
              ListenableBuilder(listenable: _ws.recent!, builder: (context, _) => _recentList(theme, scheme)),
          ],
        ),
      ),
    );
  }

  Widget _dropZone(ThemeData theme, ColorScheme scheme) {
    return AnimatedContainer(
      key: const ValueKey('drop-zone'),
      duration: const Duration(milliseconds: 150),
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl, vertical: AppSpacing.xxl + AppSpacing.lg),
      decoration: BoxDecoration(
        color: _dragging ? scheme.primary.withValues(alpha: 0.08) : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _dragging ? scheme.primary : scheme.outlineVariant, width: _dragging ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.downloadSimple,
            size: 48,
            color: _dragging ? scheme.primary : scheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(_l10n.homeEmptyTitle, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _l10n.homeEmptySubtitle,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.icon(
                onPressed: _open,
                icon: const AppIcon(AppIcons.folderOpen),
                label: Text(_l10n.actionOpen),
              ),
              OutlinedButton.icon(
                onPressed: _newFile,
                icon: const AppIcon(AppIcons.filePlus),
                label: Text(_l10n.actionNewFile),
              ),
              OutlinedButton.icon(
                onPressed: _fromClipboard,
                icon: const AppIcon(AppIcons.clipboardText),
                label: Text(_l10n.actionFromClipboard),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 최근 파일 (F-07). 누르면 열고, X 는 목록에서만 뺀다.
  Widget _recentList(ThemeData theme, ColorScheme scheme) {
    final paths = _ws.recent!.paths.take(10).toList();
    if (paths.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      key: const ValueKey('recent-files'),
      constraints: const BoxConstraints(maxWidth: 560),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm, bottom: AppSpacing.xs),
              child: Text(
                _l10n.recentTitle,
                style: theme.textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            for (final path in paths) _recentItem(theme, scheme, path),
          ],
        ),
      ),
    );
  }

  /// 문서가 열려 있을 때의 앱 바 열기 단추 (F-07): 최근 파일이 있으면 목록과 "파일 고르기"를 펼치고, 없으면 바로 파일 고르는 창.
  /// 단축키·메뉴 막대의 열기는 늘 바로 파일 고르는 창이다.
  Widget _openButton(String tooltip) {
    Widget button(VoidCallback onPressed) => IconButton(
      key: const ValueKey('open-button'),
      tooltip: tooltip,
      icon: const AppIcon(AppIcons.folderOpen),
      onPressed: onPressed,
    );
    final recent = _ws.recent;
    if (recent == null) return button(_open);
    return ListenableBuilder(
      listenable: recent,
      builder: (context, _) {
        // "파일 고르기"가 스크롤 아래로 숨지 않게 시작 화면처럼 10개만.
        final paths = recent.paths.take(10).toList();
        return MenuAnchor(
          menuChildren: [
            for (final path in paths)
              MenuItemButton(
                key: ValueKey('open-menu-$path'),
                leadingIcon: const AppIcon(AppIcons.fileText, size: 18),
                trailingIcon: _recentRemoveButton(path),
                onPressed: () => unawaited(_openRecent(path)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: SizedBox(width: 320, child: _recentLabel(Theme.of(context).colorScheme, path)),
                ),
              ),
            if (paths.isNotEmpty) const Divider(key: ValueKey('open-menu-divider'), height: 8),
            MenuItemButton(
              key: const ValueKey('open-menu-pick'),
              leadingIcon: const AppIcon(AppIcons.folderOpen, size: 18),
              onPressed: _open,
              child: Text(_l10n.recentPickFile),
            ),
          ],
          builder: (context, menu, _) => button(() {
            if (menu.isOpen) {
              menu.close();
            } else if (paths.isEmpty) {
              _open();
            } else {
              menu.open();
            }
          }),
        );
      },
    );
  }

  /// 메뉴에서 고른 파일을 열고 바로 입력할 수 있게 편집기로 포커스를 옮긴다.
  Future<void> _openRecent(String path) async {
    await _openPath(path);
    if (mounted) _ws.active?.focusNode.requestFocus();
  }

  Widget _recentRemoveButton(String path) => IconButton(
    tooltip: _l10n.recentRemove,
    iconSize: 16,
    visualDensity: VisualDensity.compact,
    icon: const AppIcon(AppIcons.x),
    onPressed: () => _ws.recent!.remove(path),
  );

  /// 파일 이름과 그 아래 폴더.
  Widget _recentLabel(ColorScheme scheme, String path) {
    final cut = path.lastIndexOf(RegExp(r'[/\\]'));
    final name = cut < 0 ? path : path.substring(cut + 1);
    final folder = cut < 0 ? '' : path.substring(0, cut);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.userContent.copyWith(color: scheme.onSurface),
        ),
        if (folder.isNotEmpty)
          Text(
            folder,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.userContent.copyWith(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _recentItem(ThemeData theme, ColorScheme scheme, String path) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _openPath(path),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.sm, top: AppSpacing.xs, bottom: AppSpacing.xs),
          child: Row(
            children: [
              AppIcon(AppIcons.fileText, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _recentLabel(scheme, path)),
              _recentRemoveButton(path),
            ],
          ),
        ),
      ),
    );
  }

  /// 앱 밖에서 바뀐 파일 알림 줄 (F-06): 바뀜 → 다시 읽기 / 내 것 유지, 지워짐 → 알림만.
  Widget _externalBar(EditorDocument doc) {
    final scheme = Theme.of(context).colorScheme;
    final name = _title(doc);
    final deleted = doc.external == ExternalChange.deleted;
    return Material(
      key: const ValueKey('external-bar'),
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        child: Row(
          children: [
            AppIcon(AppIcons.warning, size: 18, color: scheme.onTertiaryContainer),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                deleted ? _l10n.externalDeleted(name) : _l10n.externalModified(name),
                style: AppFonts.userContent.copyWith(color: scheme.onTertiaryContainer),
              ),
            ),
            if (!deleted) ...[
              for (final (label, action) in [
                (_l10n.externalReload, () => _reloadFromDisk(doc)),
                (_l10n.externalKeepMine, doc.keepMine),
              ])
                TextButton(
                  // 칠한 바탕 위 주색 글씨는 읽기 어렵다: 알림 줄과 같은 글자색, 굵게.
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onTertiaryContainer,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: action,
                  child: Text(label),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _reloadFromDisk(EditorDocument doc) async {
    try {
      await _ws.reloadFromDisk(doc);
    } on FileSystemException catch (e) {
      if (mounted) _error(_l10n.openFailed(_describe(e)), e);
    }
  }

  /// 문서마다의 편집기 키. 탭을 다른 영역으로 옮기면 편집기를 새로 만들지 않고 그대로 옮긴다 — 커서·스크롤이 남고,
  /// 같은 컨트롤러에 편집기가 새로 붙으며 내는 알림이 화면을 그리는 도중에 오지 않는다 (옛 편집기·상태 줄이 아직 듣고 있다).
  final _editorKeys = <String, GlobalKey>{};

  GlobalKey _editorKey(EditorDocument doc) => _editorKeys.putIfAbsent(doc.id, GlobalKey.new);

  /// 편집 영역: 영역 하나, 또는 나뉜 두 영역 (F-10).
  Widget _editorView(BuildContext context) {
    final open = {for (final d in _ws.documents) d.id};
    _editorKeys.removeWhere((id, _) => !open.contains(id));
    return _splitView();
  }

  Widget _splitView() => _SplitView(
    axis: _ws.split ?? SplitAxis.row,
    ratio: _ws.splitRatio,
    onRatio: _ws.setSplitRatio,
    first: _paneView(0),
    second: _ws.isSplit ? _paneView(1) : null,
  );

  /// 한 영역: 탭 줄, 디스크 변경 알림, 편집기(또는 미리 보기). 영역 안 어디에 포커스가 가도 그 영역이 "지금 영역"이 된다.
  Widget _paneView(int pane) {
    final doc = _ws.activeIn(pane);
    return Focus(
      key: ValueKey('pane-$pane'),
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (has) {
        if (has) _ws.focusPane(pane);
      },
      child: doc == null ? const SizedBox.shrink() : _documentView(pane, doc),
    );
  }

  Widget _documentView(int pane, EditorDocument doc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TabStrip(
          workspace: _ws,
          pane: pane,
          titleOf: _title,
          closeTooltip: _l10n.actionCloseTab,
          onClose: _close,
          onMenu: (doc, at) => unawaited(_tabMenu(doc, at)),
        ),
        const Divider(height: 1),
        if (!_fullScreen) ...[_toolbar(pane, doc), const Divider(height: 1)],
        if (doc.external != ExternalChange.none) _externalBar(doc),
        Expanded(child: _documentBody(doc)),
      ],
    );
  }

  /// 탭 줄 아래의 도구 줄. 단추를 누른 영역이 "지금 영역"이 된다 (분할 화면에서 상태 줄·명령이 그 문서를 본다).
  Widget _toolbar(int pane, EditorDocument doc) {
    final commands = editorCommands(this);
    VoidCallback inPane(VoidCallback action) => () {
      _ws.focusPane(pane);
      action();
    };
    return EditorToolbar(
      document: doc,
      tooltip: (id) => commands.tooltip(id, _l10n, mac: _mac),
      onFoldAll: inPane(() => foldAll(doc.chunks)),
      onUnfoldAll: inPane(() => unfoldAll(doc.controller, doc.chunks)),
      onFormat: inPane(() => formatDocument(doc)),
      onPreview: inPane(doc.togglePreview),
      onSplitPreview: inPane(doc.toggleSplitPreview),
      onSave: inPane(() => _save(doc)),
      onSaveAs: inPane(() => _save(doc, saveAs: true)),
    );
  }

  /// 보기 방식(W-01)에 따라 편집기, 뷰어, 또는 둘을 나란히. 편집기는 문서마다의 키로 옮겨 다녀 새로 만들지 않는다 —
  /// 보기로 바꿔도 가려 둘 뿐이라 돌아오면 커서·스크롤이 그대로다.
  Widget _documentBody(EditorDocument doc) {
    // 그림 (W-02): 편집기 없이 뷰어만.
    final imageViewer = doc.viewOnly ? viewerFor(doc) : null;
    if (imageViewer != null) {
      return ViewerPane(key: ValueKey('${doc.id}#image'), document: doc, viewer: imageViewer);
    }
    final editor = _EditorView(
      key: _editorKey(doc),
      document: doc,
      onSave: () => _save(doc),
      commands: () {
        _ws.activateDocument(doc);
        return editorCommands(this);
      },
    );
    final viewer = viewerFor(doc);
    if (viewer == null) return editor;
    return switch (doc.viewMode) {
      ViewMode.edit => editor,
      ViewMode.view => IndexedStack(
        index: 1,
        sizing: StackFit.expand,
        children: [
          editor,
          ViewerPane(key: ValueKey('${doc.id}#view'), document: doc, viewer: viewer),
        ],
      ),
      ViewMode.split => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: editor),
          const VerticalDivider(width: 1),
          Expanded(
            child: ViewerPane(
              key: ValueKey('${doc.id}#split'),
              document: doc,
              viewer: viewer,
              editorScroll: doc.scroll.verticalScroller,
            ),
          ),
        ],
      ),
    };
  }

  /// 상태 줄은 편집 영역과 폴더 찾기 패널 아래, 맨 밑이다.
  Widget _statusBar(EditorDocument doc) => StatusBar(
    document: doc,
    onLanguage: doc.chooseLanguage,
    onEncoding: (action) => _onEncoding(doc, action),
    onLineEnding: (ending) => doc.changeFormat(doc.format.copyWith(lineEnding: ending)),
    onToggleReadOnly: doc.toggleReadOnly,
    onIndent: (action) {
      switch (action) {
        case UseIndent(:final style):
          doc.setIndent(style);
        case ConvertIndent(:final style):
          final lines = doc.convertIndentation(style);
          _snack(_l10n.indentConverted(lines));
      }
      doc.focusNode.requestFocus();
    },
    onPosition: () => _goToLine(doc),
  );

  void _zoom(void Function(EditorSettings settings) change) {
    final settings = EditorSettingsScope.read(context);
    if (settings != null) change(settings);
  }

  Future<void> _goToLine(EditorDocument doc) async {
    await showGoToLineDialog(context, doc.controller, chunks: doc.chunks);
    doc.focusNode.requestFocus();
  }

  Future<void> _onEncoding(EditorDocument doc, EncodingAction action) async {
    switch (action) {
      case PickOther(:final reopen):
        final picked = await showEncodingPicker(
          context,
          title: reopen ? _l10n.encodingReopenHeader : _l10n.encodingConvertHeader,
          current: doc.format.encoding,
        );
        if (picked == null || !mounted) return;
        await _onEncoding(doc, reopen ? ReopenWith(picked) : SaveAs(picked));
      case SaveAs(:final encoding, :final bom):
        doc.changeFormat(doc.format.copyWith(encoding: encoding, bom: bom));
      case ReopenWith(:final encoding):
        if (doc.dirty) {
          _snack(_l10n.reopenNeedsSave);
          return;
        }
        try {
          final next = await _ws.reopen(doc, encoding);
          if (next.readOnly == ReadOnlyReason.undecodable && mounted) _snack(_l10n.readOnlyUndecodable);
        } on FileSystemException catch (e) {
          if (mounted) _error(_l10n.openFailed(_describe(e)), e);
        }
    }
  }
}

/// 끄는 동안 창 전체에 보이는 강조 테두리와 안내. 아래 화면의 입력을 막지 않는다.
/// 나뉜 두 영역과 그 사이 손잡이. 나뉘지 않았을 때도 같은 모양(Flex 의 첫 자식)으로 두어,
/// 나누거나 풀 때 첫 영역의 편집기가 새로 만들어지지 않는다.
class _SplitView extends StatelessWidget {
  const _SplitView({required this.axis, required this.ratio, required this.onRatio, required this.first, this.second});

  final SplitAxis axis;
  final double ratio;
  final ValueChanged<double> onRatio;
  final Widget first;
  final Widget? second;

  static const _scale = 1000;

  @override
  Widget build(BuildContext context) {
    final row = axis == SplitAxis.row;
    final second = this.second;
    final firstFlex = second == null ? _scale : (ratio * _scale).round();
    return Flex(
      direction: row ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: firstFlex, child: first),
        if (second != null) ...[
          MouseRegion(
            cursor: row ? SystemMouseCursors.resizeColumn : SystemMouseCursors.resizeRow,
            child: GestureDetector(
              key: const ValueKey('split-handle'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) {
                final box = context.findRenderObject() as RenderBox?;
                if (box == null || !box.hasSize) return;
                final total = row ? box.size.width : box.size.height;
                if (total <= 0) return;
                onRatio(ratio + (row ? d.delta.dx : d.delta.dy) / total);
              },
              child: SizedBox(
                width: row ? 5 : null,
                height: row ? null : 5,
                child: Center(
                  child: Container(
                    width: row ? 1 : null,
                    height: row ? null : 1,
                    color: Theme.of(context).dividerColor,
                  ),
                ),
              ),
            ),
          ),
          Expanded(flex: _scale - firstFlex, child: second),
        ],
      ],
    );
  }
}

class _DropOverlay extends StatelessWidget {
  const _DropOverlay();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.06),
          border: Border.all(color: scheme.primary, width: 3),
        ),
        alignment: Alignment.bottomCenter,
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        child: Material(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: Text(
              AppLocalizations.of(context).dropRelease,
              style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.workspace,
    required this.pane,
    required this.titleOf,
    required this.closeTooltip,
    required this.onClose,
    required this.onMenu,
  });

  final Workspace workspace;
  final int pane;

  /// 오른쪽 단추: 탭 메뉴.
  final void Function(EditorDocument doc, Offset globalPosition) onMenu;
  final String Function(EditorDocument) titleOf;
  final String closeTooltip;
  final void Function(EditorDocument) onClose;

  static const _prose = {'plain', 'markdown'};

  static (DuotoneIcon, Color) _tabIcon(EditorDocument doc, ColorScheme scheme) {
    // 색은 색 구성의 주색(코드)과 흐린 글자색만 쓴다.
    final dim = scheme.onSurfaceVariant;
    if (doc.compare != null) return (AppIcons.columns, dim);
    if (doc.image != null) return (AppIcons.eye, dim);
    if (doc.hex) return (AppIcons.code, dim);
    return _prose.contains(doc.language.id) ? (AppIcons.fileText, dim) : (AppIcons.code, scheme.primary);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final docs = workspace.documentsIn(pane);
    final shown = workspace.activeIn(pane);
    // 나뉘어 있으면 포커스가 있는 영역의 탭에 위쪽 강조선을 긋는다.
    final marked = workspace.isSplit && workspace.focusedPane == pane;
    return SizedBox(
      key: ValueKey('tabs-$pane'),
      height: 36,
      // 탭을 끌어 순서를 바꾼다 (F-02). 탭 어디를 잡아도 끌리고, 기본 손잡이(Material 아이콘)는 그리지 않는다.
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: docs.length,
        onReorderItem: (from, to) => workspace.moveInPane(pane, from, to),
        proxyDecorator: (child, index, animation) => Material(type: MaterialType.transparency, child: child),
        itemBuilder: (context, i) {
          final doc = docs[i];
          final selected = identical(doc, shown);
          // 파일 종류 아이콘 (daylight-taskbench 의 탭과 같은 모양): 글은 문서, 코드는 꺾쇠, 비교는 두 칸.
          final (icon, iconColor) = _tabIcon(doc, scheme);
          return ReorderableDragStartListener(
            key: ValueKey(doc.id),
            index: i,
            child: Material(
              color: selected ? scheme.surfaceContainerHighest : Colors.transparent,
              // 고른 탭은 아래에 강조선. 나뉘어 있으면 포커스가 있는 영역의 탭에 위쪽 선도 긋는다.
              shape: Border(
                top: selected && marked ? BorderSide(color: scheme.primary, width: 2) : BorderSide.none,
                bottom: selected ? BorderSide(color: scheme.primary, width: 2) : BorderSide.none,
              ),
              child: InkWell(
                onTap: () {
                  workspace.activateDocument(doc);
                  doc.focusNode.requestFocus();
                },
                onSecondaryTapUp: (d) => onMenu(doc, d.globalPosition),
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
                  child: Row(
                    children: [
                      AppIcon(icon, size: 16, color: iconColor),
                      const SizedBox(width: 6),
                      Text(
                        doc.dirty ? '● ${titleOf(doc)}' : titleOf(doc),
                        style: AppFonts.userContent.copyWith(
                          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                          fontStyle: doc.isUntitled ? FontStyle.italic : FontStyle.normal,
                        ),
                      ),
                      IconButton(
                        tooltip: closeTooltip,
                        iconSize: 14,
                        visualDensity: VisualDensity.compact,
                        icon: const AppIcon(AppIcons.x),
                        onPressed: () => onClose(doc),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 최소 편집 화면. 구문 강조·접기·찾기·상태 줄은 M1 3단계에서 붙인다.
/// 편집 화면. 색은 편집기 색 테마(V-06), 강조 언어는 문서의 언어(V-01). 큰 파일은 강조하지 않는다.
/// 접기(V-02)는 아직 보이지 않으므로 접기 분석도 끈다 (PLAN.md §3.2 P3).
class _EditorView extends StatelessWidget {
  const _EditorView({super.key, required this.document, required this.onSave, required this.commands});

  /// 줄 번호 칸의 여백 (배율을 곱한다): 왼쪽 가장자리, 번호와 접기 표시 사이, 접기 표시 뒤.
  static const _gutterStart = 12.0;
  static const _gutterGap = 6.0;
  static const _gutterEnd = 4.0;

  /// 줄 번호 칸 경계에서 글 첫 글자까지. 들여쓰기 안내선도 여기서 시작한다.
  static const _textInset = 10.0;

  final EditorDocument document;
  final VoidCallback onSave;

  /// 오른쪽 클릭 메뉴의 명령 (editor_context_menu.dart).
  final CommandRegistry Function() commands;

  /// 세션에서 되살린 맨 위 줄로 스크롤한다. 줄 높이는 처음 배치한 줄에서 얻고, 되살릴 접힌 곳이 있으면 접은 뒤에 한다
  /// (접으면 아래 줄이 올라온다). 둘 다 비동기라 잠깐씩 기다린다 — 접기 분석이 1초 안에 끝나지 않으면 그냥 스크롤한다.
  /// 줄 바꿈이 없으므로 보이는 줄 n 의 위치는 n × 줄 높이다.
  static void _scrollToRestoredTop(EditorDocument document, {required bool wrap, int tries = 60}) {
    final line = document.restoreTopLine;
    if (line == null) return;
    final paragraphs = document.indicator?.value?.paragraphs;
    final vertical = document.scroll.verticalScroller;
    final waiting = paragraphs == null || paragraphs.isEmpty || !vertical.hasClients || document.restoreFolds != null;
    if (waiting && tries > 0) {
      Future<void>.delayed(
        const Duration(milliseconds: 16),
        () => _scrollToRestoredTop(document, wrap: wrap, tries: tries - 1),
      );
      return;
    }
    if (paragraphs == null || paragraphs.isEmpty || !vertical.hasClients) return;
    document.restoreTopLine = null;
    final index = displayIndexOf(document.controller.codeLines, line);
    // 줄 바꿈 중에는 줄마다 높이가 달라 곱셈으로 찾지 못한다: 그 줄이 보이게 편집기에 맡긴다.
    if (wrap) {
      document.controller.makePositionCenterIfInvisible(CodeLinePosition(index: index, offset: 0));
      return;
    }
    vertical.jumpTo((index * paragraphs.first.preferredLineHeight).clamp(0, vertical.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final settings = EditorSettingsScope.maybeOf(context);
    // 아주 긴 줄이 있으면 줄 바꿈을 하지 않는다 (긴 줄은 잘라 그린다, PLAN.md §4.3).
    final wrap = (settings?.wordWrap ?? false) && !document.longLines;
    if (document.restoreTopLine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRestoredTop(document, wrap: wrap));
    } else if (document.revealCursor) {
      // 스크롤 위치가 없는 예전 세션: 편집기가 배치된 뒤 커서 줄을 화면에 보인다.
      document.revealCursor = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => document.controller.makeCursorCenterIfInvisible());
    }
    final theme = settings?.colorTheme ?? EditorColorTheme.app;
    final zoom = settings?.zoom ?? 1;
    final font = settings?.font ?? const EditorFont();
    final colors = EditorColors.of(context, theme);
    final normal = StatusBar.highlightOn(document);
    final view = ZoomWheel(
      scrollers: [document.scroll.verticalScroller, document.scroll.horizontalScroller],
      child: EditorContextMenu(
        controller: document.controller,
        focusNode: document.focusNode,
        readOnly: document.readOnly != null,
        commands: commands,
        builder: (toolbar) => CodeEditor(
          toolbarController: toolbar,
          controller: document.controller,
          scrollController: document.scroll,
          findController: document.find,
          focusNode: document.focusNode,
          findBuilder: (context, find, readOnly) => FindPanel(controller: find, readOnly: readOnly),
          // Windows·Linux 는 Windows 관례의 낱말 이동 키 (editor_shortcuts.dart).
          shortcutsActivatorsBuilder: const AppShortcutsBuilder(),
          autofocus: true,
          readOnly: document.readOnly != null,
          wordWrap: wrap,
          // 긴 줄 보호 (PLAN.md §4.3).
          maxLengthSingleLineRendering: document.longLines ? DocumentLimits.longLine : null,
          // 큰 파일은 접기 분석을 끈다 (P3).
          chunkAnalyzer: chunkAnalyzerFor(document.language, enabled: normal),
          padding: const EdgeInsets.only(left: _textInset, right: AppSpacing.sm, top: AppSpacing.xs),
          shortcutOverrideActions: {
            CodeShortcutSaveIntent: CallbackAction<CodeShortcutSaveIntent>(onInvoke: (_) => onSave()),
            // 주석 전환 (E-03): 언어별 규칙은 앱에 있다.
            CodeShortcutCommentIntent: CallbackAction<CodeShortcutCommentIntent>(
              onInvoke: (intent) => toggleCommentIn(document, block: !intent.single),
            ),
          },
          style: colors.style(
            language: document.language,
            highlightOn: StatusBar.syntaxOn(document),
            zoom: zoom,
            editorFont: font,
          ),
          indicatorBuilder: (context, editing, chunks, notifier) {
            document.chunks = chunks;
            document.indicator = notifier;
            // 줄 번호 칸: 편집기보다 조금 밝거나 어두운 배경, 앞뒤 여백, 접기 표시, 오른쪽 경계선. 끝에 들여쓰기 안내선(폭 0).
            return Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.gutterBackground,
                    border: Border(right: BorderSide(color: colors.gutterBorder)),
                  ),
                  child: Row(
                    children: [
                      // 앞 여백 자리에 북마크 점 (S-06): 줄 번호 칸 폭은 그대로.
                      BookmarkMargin(
                        width: _gutterStart * zoom,
                        document: document,
                        indicator: notifier,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      DefaultCodeLineNumber(
                        controller: editing,
                        notifier: notifier,
                        minNumberCount: 3,
                        textStyle: colors.lineNumberStyle(focused: false, zoom: zoom, font: font),
                        focusedTextStyle: colors.lineNumberStyle(focused: true, zoom: zoom, font: font),
                      ),
                      SizedBox(width: _gutterGap * zoom),
                      if (normal)
                        DefaultCodeChunkIndicator(
                          width: 14 * zoom,
                          controller: chunks,
                          notifier: notifier,
                          painter: DefaultCodeChunkIndicatorPainter(
                            color: colors.lineNumber,
                            size: Size.square(8 * zoom),
                          ),
                        )
                      else
                        SizedBox(width: 14 * zoom),
                      SizedBox(width: _gutterEnd * zoom),
                    ],
                  ),
                ),
                IndentGuides(
                  editing: editing,
                  indicator: notifier,
                  horizontal: document.scroll.horizontalScroller,
                  charWidth: EditorColors.spaceWidthOf(editorTextStyle(zoom, font)),
                  textInset: _textInset,
                  colors: colors.guideColors,
                ),
                // 공백·탭·줄끝 (V-09). 꺼져 있어도 두어 줄 번호 칸의 모양을 바꾸지 않는다.
                WhitespaceMarks(
                  editing: editing,
                  indicator: notifier,
                  horizontal: document.scroll.horizontalScroller,
                  textInset: _textInset,
                  color: colors.lineNumber.withValues(alpha: 0.75),
                  spaces: settings?.showWhitespace ?? false,
                  lineEnd: (settings?.showLineEnds ?? false) ? document.format.lineEnding.label : null,
                  labelStyle: editorTextStyle(zoom, font),
                ),
                // 짝 괄호 (S-07): 큰 파일에서는 끈다 (강조와 같다).
                if (normal)
                  BracketHighlight(
                    editing: editing,
                    indicator: notifier,
                    horizontal: document.scroll.horizontalScroller,
                    textStyle: editorTextStyle(zoom, font),
                    textInset: _textInset,
                    color: Theme.of(context).colorScheme.primary,
                    marks: syntaxMarksFor(document.language.id),
                  ),
                // 찾기의 "선택 영역에서" 범위 (Q-02).
                FindRangeHighlight(
                  find: document.find,
                  editing: editing,
                  indicator: notifier,
                  horizontal: document.scroll.horizontalScroller,
                  textInset: _textInset,
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                ),
              ],
            );
          },
        ),
      ),
    );
    // 단어 자동 완성 (E-08): 설정이 켜져 있고, 고칠 수 있는 보통 크기 문서에서. 감싸기는 늘 한다 — 조건에 따라 감쌌다
    // 말았다 하면 위젯 모양이 바뀌어 편집기가 새로 만들어진다 (읽기 전용을 켜고 끌 때 그리는 도중 오류가 났다).
    return CodeAutocomplete(
      viewBuilder: wordCompletionView,
      promptsBuilder: WordPromptsBuilder(
        document,
        enabled: (settings?.wordCompletion ?? true) && normal && document.readOnly == null,
      ),
      child: view,
    );
  }
}
