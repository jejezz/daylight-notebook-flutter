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

class Workspace extends ChangeNotifier {
  Workspace({required this.copies, this.recent, bool? windows}) : _windows = windows ?? Platform.isWindows;

  final SaveCopies copies;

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

  @override
  void dispose() {
    for (final d in _documents) {
      d.removeListener(notifyListeners);
      d.dispose();
    }
    _documents.clear();
    super.dispose();
  }
}
