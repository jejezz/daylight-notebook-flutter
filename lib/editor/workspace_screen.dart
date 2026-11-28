// 메인 화면. 문서가 없으면 시작 화면(열기·새 파일·클립보드에서 가져오기), 있으면 탭과 편집기.
// 시작 화면은 ui-ux.md §6 의 빈 상태(주 행동 하나)와 다르게 행동이 셋이다 — UI_UX.md 에 적었다.
// 주 행동은 "열기" 하나만 FilledButton 이고 나머지 둘은 보조 버튼이다.

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../app_identity.dart';
import '../core/document/document_io.dart';
import '../core/document/safe_write.dart';
import '../l10n/app_localizations.dart';
import '../settings/settings_dialog.dart';
import '../theme/app_theme.dart';
import '../window/focus_tint.dart';
import 'editor_document.dart';
import 'workspace.dart';

typedef PickOpenPath = Future<String?> Function();
typedef PickSavePath = Future<String?> Function(String suggestedName);
typedef ReadClipboard = Future<String?> Function();

Future<String?> _pickOpen() async => (await openFile())?.path;

Future<String?> _pickSave(String suggestedName) async => (await getSaveLocation(suggestedName: suggestedName))?.path;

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
  });

  final Workspace workspace;
  final VoidCallback onAbout;
  final PickOpenPath pickOpen;
  final PickSavePath pickSave;
  final ReadClipboard readClipboard;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  Workspace get _ws => widget.workspace;
  AppLocalizations get _l10n => AppLocalizations.of(context);

  // ── 동작 ──────────────────────────────────────────────

  Future<void> _open() async {
    final path = await widget.pickOpen();
    if (path == null || !mounted) return;
    try {
      final doc = await _ws.open(path);
      final notice = switch (doc.readOnly) {
        ReadOnlyReason.binary => _l10n.readOnlyBinary,
        ReadOnlyReason.undecodable => _l10n.readOnlyUndecodable,
        ReadOnlyReason.lineTooLong => _l10n.readOnlyLineTooLong,
        ReadOnlyReason.tooLarge => _l10n.readOnlyTooLarge,
        null => null,
      };
      if (notice != null) _snack(notice);
    } on FileSystemException catch (e) {
      _error(_l10n.openFailed(_describe(e)), e);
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
    var path = doc.path;
    if (path == null || saveAs) {
      path = await widget.pickSave(doc.fileName ?? '${_title(doc)}.txt');
      if (path == null || !mounted) return false;
    }
    try {
      final result = await _ws.save(doc, path: path);
      if (!mounted) return false;
      switch (result) {
        case Saved():
          return true;
        case Unencodable(:final character, :final line, :final column):
          _error(
            _l10n.saveUnencodable(character, doc.format.encodingLabel, line + 1, column + 1),
            null,
          );
          return false;
      }
    } on SaveException catch (e) {
      _error(_l10n.saveFailed(_describe(e.cause)), e);
      return false;
    }
  }

  Future<void> _close(EditorDocument doc) async {
    if (doc.dirty) {
      final answer = await _askUnsaved(doc);
      if (answer == _Unsaved.cancel || !mounted) return;
      if (answer == _Unsaved.save && !await _save(doc)) return;
    }
    _ws.close(doc);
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
  void _error(String message, Object? cause) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: _l10n.commonCopy,
            onPressed: () => Clipboard.setData(ClipboardData(text: cause == null ? message : '$message\n$cause')),
          ),
        ),
      );
  }

  String _describe(Object e) => e is FileSystemException ? (e.osError?.message ?? e.message) : '$e';

  String _title(EditorDocument doc) => doc.fileName ?? _l10n.untitledName(doc.untitledNumber ?? 0);

  // ── 화면 ──────────────────────────────────────────────

  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    final mac = Platform.isMacOS;
    SingleActivator key(LogicalKeyboardKey k, {bool shift = false}) =>
        SingleActivator(k, meta: mac, control: !mac, shift: shift);
    final active = _ws.active;
    return {
      key(LogicalKeyboardKey.keyO): _open,
      key(LogicalKeyboardKey.keyN): _newFile,
      key(LogicalKeyboardKey.keyV, shift: true): _fromClipboard,
      key(LogicalKeyboardKey.comma): () => showSettingsDialog(context),
      if (active != null) ...{
        key(LogicalKeyboardKey.keyS): () => _save(active),
        key(LogicalKeyboardKey.keyS, shift: true): () => _save(active, saveAs: true),
        key(LogicalKeyboardKey.keyW): () => _close(active),
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _ws,
      builder: (context, _) => CallbackShortcuts(
        bindings: _shortcuts(),
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              flexibleSpace: const FocusTint(),
              title: const Text(AppIdentity.displayName),
              actions: [
                if (!_ws.isEmpty) ...[
                  IconButton(tooltip: _l10n.actionOpen, icon: const Icon(Icons.folder_open_rounded), onPressed: _open),
                  IconButton(tooltip: _l10n.actionNewFile, icon: const Icon(Icons.note_add_outlined), onPressed: _newFile),
                  IconButton(
                    tooltip: _l10n.actionFromClipboard,
                    icon: const Icon(Icons.content_paste_go_rounded),
                    onPressed: _fromClipboard,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                IconButton(
                  tooltip: _l10n.settingsTooltip,
                  icon: const Icon(Icons.settings_rounded),
                  onPressed: () => showSettingsDialog(context),
                ),
                IconButton(
                  tooltip: _l10n.aboutTooltip,
                  icon: const Icon(Icons.info_outline_rounded),
                  onPressed: widget.onAbout,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
            ),
            body: _ws.isEmpty ? _startView(context) : _editorView(context),
          ),
        ),
      ),
    );
  }

  Widget _startView(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(AppIdentity.iconAsset, width: 48, height: 48),
          const SizedBox(height: AppSpacing.lg),
          Text(_l10n.homeEmptyTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.icon(
                onPressed: _open,
                icon: const Icon(Icons.folder_open_rounded),
                label: Text(_l10n.actionOpen),
              ),
              OutlinedButton.icon(
                onPressed: _newFile,
                icon: const Icon(Icons.note_add_outlined),
                label: Text(_l10n.actionNewFile),
              ),
              OutlinedButton.icon(
                onPressed: _fromClipboard,
                icon: const Icon(Icons.content_paste_go_rounded),
                label: Text(_l10n.actionFromClipboard),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _editorView(BuildContext context) {
    final doc = _ws.active!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TabStrip(
          workspace: _ws,
          titleOf: _title,
          closeTooltip: _l10n.actionCloseTab,
          onClose: _close,
        ),
        const Divider(height: 1),
        Expanded(
          child: _EditorView(key: ValueKey(doc.id), document: doc, onSave: () => _save(doc)),
        ),
      ],
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.workspace, required this.titleOf, required this.closeTooltip, required this.onClose});

  final Workspace workspace;
  final String Function(EditorDocument) titleOf;
  final String closeTooltip;
  final void Function(EditorDocument) onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final docs = workspace.documents;
    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: docs.length,
        itemBuilder: (context, i) {
          final doc = docs[i];
          final selected = identical(doc, workspace.active);
          return Material(
            color: selected ? scheme.surfaceContainerHighest : Colors.transparent,
            child: InkWell(
              onTap: () => workspace.activate(i),
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xs),
                child: Row(
                  children: [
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
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => onClose(doc),
                    ),
                  ],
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
class _EditorView extends StatelessWidget {
  const _EditorView({super.key, required this.document, required this.onSave});

  final EditorDocument document;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = AppFonts.mono.copyWith(
      fontSize: 13,
      height: 1.5,
      fontFamilyFallback: [...AppFonts.mono.fontFamilyFallback!, ...AppFonts.fallback],
    );
    return CodeEditor(
      controller: document.controller,
      autofocus: true,
      readOnly: document.readOnly != null,
      wordWrap: false,
      // 긴 줄 보호 (PLAN.md §4.3). 줄 바꿈은 이미 꺼져 있다.
      maxLengthSingleLineRendering: document.longLines ? DocumentLimits.longLine : null,
      padding: const EdgeInsets.only(left: AppSpacing.xs, right: AppSpacing.sm, top: AppSpacing.xs),
      shortcutOverrideActions: {
        CodeShortcutSaveIntent: CallbackAction<CodeShortcutSaveIntent>(onInvoke: (_) => onSave()),
      },
      style: CodeEditorStyle(
        fontSize: text.fontSize,
        fontFamily: text.fontFamily,
        fontFamilyFallback: text.fontFamilyFallback,
        fontHeight: text.height,
        textColor: scheme.onSurface,
        backgroundColor: scheme.surface,
        selectionColor: scheme.primary.withValues(alpha: 0.25),
        cursorColor: scheme.primary,
        cursorLineColor: scheme.onSurface.withValues(alpha: 0.04),
      ),
      indicatorBuilder: (context, editing, chunks, notifier) => DefaultCodeLineNumber(
        controller: editing,
        notifier: notifier,
        textStyle: text.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.6)),
        focusedTextStyle: text.copyWith(color: scheme.onSurface),
      ),
    );
  }
}
