// 자동 저장 (FEATURES.md F-12, 설정에서 켠다). 입력이 [delay] 동안 멈추거나 창을 벗어나면, 파일이 있는 수정한
// 문서를 원래 파일에 저장한다.
//
// 묻는 창을 띄우지 않으므로 사람이 골라야 하는 경우는 저장하지 않는다: 이름 없는 새 문서, 읽기 전용, 원본을 잃는
// 문서, 앱 밖에서 바뀌었거나 지워진 파일, 줄끝이 섞인 파일(저장하면 하나로 바뀐다), 큰 파일
// (DocumentLimits.largeBytes 초과), 화면이 붙잡아 둔 문서([hold]: 저장을 묻는 중). 쓰기 직전에 디스크가 마지막으로
// 본 것과 같은지 확인한다. 저장하지 못하면(권한, 그 인코딩에 없는 글자) 한 번 알리고, 글이나 형식이 다시 바뀔
// 때까지 다시 하지 않는다 — 저장하지 못한 글은 백업(F-05)이 지킨다.

import 'dart:async';
import 'dart:io';

import '../core/document/document_io.dart';
import '../core/document/safe_write.dart';
import 'editor_document.dart';
import 'workspace.dart';

/// 자동 저장이 하지 못한 까닭: 표현할 수 없는 글자, 또는 입출력 실패.
typedef AutoSaveProblem = void Function(EditorDocument document, Object cause);

class AutoSaver {
  AutoSaver({
    required this.workspace,
    required this.enabled,
    required this.onProblem,
    this.delay = const Duration(seconds: 3),
  }) {
    workspace.addListener(_sync);
    _sync();
  }

  final Workspace workspace;
  final bool Function() enabled;
  final AutoSaveProblem onProblem;
  final Duration delay;

  final _watched = <EditorDocument, void Function()>{};
  final _timers = <EditorDocument, Timer>{};

  final _held = <EditorDocument, int>{};

  /// 저장할지·어디에 저장할지 묻는 동안은 [doc] 을 저장하지 않는다. [action] 이 끝나면 다시 센다.
  Future<T> hold<T>(EditorDocument doc, Future<T> Function() action) async {
    _held[doc] = (_held[doc] ?? 0) + 1;
    _timers.remove(doc)?.cancel();
    try {
      return await action();
    } finally {
      final left = _held[doc]! - 1;
      if (left == 0) {
        _held.remove(doc);
        if (!_disposed && workspace.documents.contains(doc)) schedule(doc);
      } else {
        _held[doc] = left;
      }
    }
  }

  /// 저장하지 못한 때의 (글, 형식). 같으면 다시 하지 않는다.
  final _failed = <EditorDocument, (Object, Object)>{};
  bool _disposed = false;

  /// 열린 문서를 따라 지켜본다.
  void _sync() {
    final open = workspace.documents.toSet();
    for (final doc in _watched.keys.toList()) {
      if (!open.contains(doc)) _forget(doc);
    }
    for (final doc in open) {
      if (_watched.containsKey(doc)) continue;
      void changed() => schedule(doc);
      _watched[doc] = changed;
      doc.edits.addListener(changed);
      schedule(doc);
    }
  }

  void _forget(EditorDocument doc) {
    final listener = _watched.remove(doc);
    if (listener != null) {
      // 닫혀 dispose 된 문서여도 removeListener 는 괜찮다.
      doc.edits.removeListener(listener);
    }
    _timers.remove(doc)?.cancel();
    _failed.remove(doc);
  }

  /// [delay] 뒤에 저장한다. 그 사이에 또 바뀌면 다시 센다.
  void schedule(EditorDocument doc) {
    _timers.remove(doc)?.cancel();
    if (_disposed || !enabled() || !_eligible(doc)) return;
    _timers[doc] = Timer(delay, () => unawaited(_save(doc)));
  }

  /// 설정을 켠 때: 이미 수정돼 있는 문서도 저장한다.
  void scheduleAll() {
    for (final doc in workspace.documents) {
      schedule(doc);
    }
  }

  /// 기다리지 않고 지금 저장한다 (창을 벗어날 때).
  Future<void> flush() async {
    if (_disposed || !enabled()) return;
    for (final doc in workspace.documents) {
      _timers.remove(doc)?.cancel();
      await _save(doc);
    }
  }

  bool _eligible(EditorDocument doc) =>
      doc.dirty &&
      doc.path != null &&
      !doc.viewOnly &&
      doc.readOnly == null &&
      doc.external == ExternalChange.none &&
      !doc.mixedLineEndings &&
      !_held.containsKey(doc) &&
      (doc.diskLength ?? 0) <= DocumentLimits.largeBytes &&
      _failed[doc] != (doc.controller.codeLines, doc.format);

  Future<void> _save(EditorDocument doc) async {
    _timers.remove(doc);
    if (_disposed || !enabled() || !workspace.documents.contains(doc) || !_eligible(doc)) return;
    if (workspace.isSaving(doc)) {
      schedule(doc);
      return;
    }
    final snapshot = (doc.controller.codeLines, doc.format);
    try {
      // 마지막으로 본 뒤에 다른 프로그램이 바꿨으면 덮어쓰지 않는다: 바깥 변경(F-06)으로 넘긴다.
      final stat = await File(doc.path!).stat();
      if (_disposed || !workspace.documents.contains(doc)) return;
      final seen = doc.diskModified;
      if (stat.type == FileSystemEntityType.notFound ||
          seen == null ||
          !stat.modified.isAtSameMomentAs(seen) ||
          stat.size != doc.diskLength) {
        await workspace.checkDisk();
        return;
      }
      if (!_eligible(doc)) return;
      final result = await workspace.save(doc);
      if (result is Unencodable) {
        _failed[doc] = snapshot;
        if (!_disposed) onProblem(doc, result);
        return;
      }
    } on SaveException catch (e) {
      _failed[doc] = snapshot;
      if (!_disposed) onProblem(doc, e);
      return;
    } on FileSystemException catch (e) {
      _failed[doc] = snapshot;
      if (!_disposed) onProblem(doc, e);
      return;
    }
    // 쓰는 동안 입력했으면 이어서.
    if (workspace.documents.contains(doc) && doc.dirty) schedule(doc);
  }

  void dispose() {
    _disposed = true;
    workspace.removeListener(_sync);
    for (final doc in _watched.keys.toList()) {
      _forget(doc);
    }
  }
}
