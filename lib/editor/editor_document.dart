// 열려 있는 문서 하나 = 탭 하나 (PLAN.md §4.2 의 Document + Tab 을 M1 2단계 전까지 합쳐 둔 것).
//
// 수정 여부는 글 전체를 비교하지 않고 편집기의 줄 목록(CodeLines)이 저장 시점의 것과 같은 객체인지로 안다.
// 커서만 움직이면 줄 목록은 그대로다 (PLAN.md §3.2 P1). 실행 취소로 저장 시점의 모양에 돌아와도
// 새 객체면 "수정됨"으로 남을 수 있다 — 글을 더 비교하는 것은 P1 수정(M1 4단계)에서 정한다.

import 'dart:async';
import 'dart:isolate';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

import '../core/document/document_io.dart';
import '../core/document/image_kind.dart';
import '../core/document/text_format.dart';
import '../core/search/search_query.dart';
import '../core/text/indent.dart';
import '../core/text/word_index.dart';
import 'compare_data.dart';
import 'huge_file.dart';
import 'file_language.dart';
import 'folding.dart';
import '../viewers/viewer.dart';

/// 디스크의 파일이 앱 밖에서 어떻게 달라졌는가 (F-06).
enum ExternalChange {
  none,

  /// 내가 고치는 중인데 디스크의 파일도 바뀌었다. 저장하면 그쪽 수정을 덮어쓴다 — 사용자가 고른다.
  modified,

  /// 디스크에서 파일이 사라졌다. 글은 남기고, 닫거나 끝낼 때 잃지 않게 "수정됨"으로 본다.
  deleted,
}

class EditorDocument extends ChangeNotifier {
  EditorDocument({
    required this.id,
    this.path,
    this.untitledNumber,
    required String text,
    required this.format,
    this.readOnly,
    this.mixedLineEndings = false,
    this.longLines = false,
    this.diskModified,
    this.diskLength,
    this.encodingConfident = true,
    FileLanguage? language,
    bool startDirty = false,
    CodeLines? lines,
    this.image,
    this.hex = false,
    this.compare,
    this.huge,
  }) : assert((path == null) != (untitledNumber == null)),
       // 큰 문서는 줄 목록을 다른 isolate 에서 미리 만들어 받는다 (prepareLines). 여기서 만들면 UI 가 멈춘다.
       controller = lines != null
           ? CodeLineEditingController(codeLines: lines)
           : CodeLineEditingController.fromText(text) {
    _language = language ?? FileLanguage.of(path, firstLine: _firstLine(text));
    // 들여쓰기 (E-05): 파일이 쓰는 것, 들여 쓴 줄이 없으면 설정의 기본값.
    _indent = detectIndentStyle(text) ?? defaultIndent;
    controller.options = _optionsFor(_indent);
    _seen = controller.codeLines;
    _saved = startDirty ? null : _seen;
    controller.addListener(_onEdit);
    // 비교 탭: 좌우를 바꾸면 탭 이름이 바뀐다.
    compare?.addListener(notifyListeners);
  }

  /// 그림 파일 (W-02): 글이 없고 뷰어로만 본다. 고칠 수 없고 저장하지 않는다.
  factory EditorDocument.image(String id, String path, ImageKind kind, {DateTime? modified, int? length}) =>
      EditorDocument(
        id: id,
        path: path,
        text: '',
        format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
        readOnly: ReadOnlyReason.image,
        diskModified: modified,
        diskLength: length,
        image: kind,
      );

  /// 바이너리 파일을 Hex 로 본다 (W-04): 글이 없고 뷰어가 파일에서 직접 읽는다. 고칠 수 없다.
  factory EditorDocument.hex(String id, String path, {DateTime? modified, int? length}) => EditorDocument(
    id: id,
    path: path,
    text: '',
    format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    readOnly: ReadOnlyReason.binary,
    diskModified: modified,
    diskLength: length,
    hex: true,
  );

  /// 두 글의 비교 (W-07): 이름 없는 보기만 문서. 세션에 남지 않는다 (이름 없고 고치지 않은 문서라).
  factory EditorDocument.comparison(String id, CompareData data) => EditorDocument(
    id: id,
    untitledNumber: 0,
    text: '',
    format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    readOnly: ReadOnlyReason.image,
    compare: data,
  );

  /// 비교 탭이면 그 내용.
  final CompareData? compare;

  /// 초대형 글 (W-09): 편집기 없이 줄 색인으로 읽기 전용. 파일에서 직접 읽는다.
  factory EditorDocument.huge(String id, String path, HugeFile file, {DateTime? modified, int? length}) =>
      EditorDocument(
        id: id,
        path: path,
        text: '',
        format: TextFormat(encoding: file.encoding, lineEnding: LineEnding.lf),
        readOnly: ReadOnlyReason.tooLarge,
        diskModified: modified,
        diskLength: length,
        huge: file,
      );

  /// 초대형 글이면 그 읽기 정보.
  final HugeFile? huge;

  /// 그림이면 그 종류. 글 문서는 null.
  final ImageKind? image;

  /// Hex 로 보는 문서.
  final bool hex;

  /// 편집기 없이 뷰어로만 보는 문서 (그림, Hex).
  bool get viewOnly => image != null || hex || compare != null || huge != null;

  /// 디스크의 파일이 바뀌었다 (보기만 하는 문서): 뷰어가 다시 읽는다.
  void diskChanged(DateTime modified, int length) {
    diskModified = modified;
    diskLength = length;
    notifyListeners();
  }

  /// 디스크에서 읽은 문서로 만든다.
  factory EditorDocument.fromLoaded(String id, LoadedDocument loaded, {CodeLines? lines}) => EditorDocument(
    id: id,
    path: loaded.path,
    text: loaded.text,
    format: loaded.format,
    readOnly: loaded.readOnly,
    mixedLineEndings: loaded.decoded.lines.mixed,
    longLines: loaded.hasLongLines,
    diskModified: loaded.modified,
    diskLength: loaded.byteLength,
    encodingConfident: loaded.decoded.confident,
    lines: lines,
  );

  /// 큰 글의 줄 목록을 다른 isolate 에서 만든다. 결과는 복사 없이 넘어온다 (Isolate.exit).
  /// 작은 글은 null: 그냥 만드는 편이 isolate 를 띄우는 것보다 빠르다.
  /// 10 MB 를 UI 에서 만들면 0.3–0.6초 멈췄다 (docs/perf.md).
  static Future<CodeLines?> prepareLines(String text) async {
    if (text.length <= DocumentLimits.isolateBytes) return null;
    return Isolate.run(() => CodeLines.fromText(text));
  }

  static String _firstLine(String text) {
    final end = text.indexOf('\n');
    return end < 0 ? (text.length > 200 ? text.substring(0, 200) : text) : text.substring(0, end);
  }

  final String id;
  final CodeLineEditingController controller;

  /// 이 문서의 찾기·바꾸기 (Q-01). 탭이 들고 있어 단축키가 포커스와 상관없이 찾기 줄을 열 수 있다.
  /// 들여 쓴 줄이 없는 문서의 들여쓰기 (설정 "새 문서의 들여쓰기"). 앱이 시작할 때와 설정이 바뀔 때 맞춘다.
  static IndentStyle defaultIndent = const IndentStyle.spaces(4);

  /// 이 문서의 들여쓰기 (E-05). Tab·Enter·들여쓰기·내어쓰기·정렬이 쓴다.
  IndentStyle get indent => _indent;
  late IndentStyle _indent;

  bool _indentChosen = false;

  /// 사용자가 직접 고른 들여쓰기 (`tab`, `space4`). 판별한 것이면 null — 세션·백업은 이것만 남긴다.
  String? get chosenIndent => _indentChosen ? _indent.encode() : null;

  /// 사용자가 들여쓰기 방식만 바꾼다 (글은 그대로). 다음 실행에도 남는다.
  void setIndent(IndentStyle style) {
    _indentChosen = true;
    if (style == _indent) return;
    _indent = style;
    controller.options = _optionsFor(style);
    notifyListeners();
  }

  /// 줄 앞의 들여쓰기를 [to] 방식으로 다시 쓰고(실행 취소 한 번) 그 방식을 쓴다. 바뀐 줄 수.
  int convertIndentation(IndentStyle to) {
    final (text, changed) = reindent(controller.text, to, tabSize: _indent.size);
    if (changed > 0) {
      // 접힌 문서는 줄 번호가 보이는 줄 기준이라 먼저 편다.
      for (var guard = 0; guard < 100000 && controller.codeLines.lineCount != controller.codeLines.length; guard++) {
        final current = controller.codeLines;
        var i = current.length - 1;
        while (i >= 0 && !current[i].chunkParent) {
          i--;
        }
        if (i < 0) break;
        controller.expandChunk(i);
      }
      final all = controller.codeLines;
      controller.runRevocableOp(
        () => controller.replaceSelection(
          text,
          CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: all.length - 1, extentOffset: all.last.length),
        ),
      );
      controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    }
    setIndent(to);
    return changed;
  }

  CodeLineOptions _optionsFor(IndentStyle s) =>
      controller.options.copyWith(indentSize: s.useTabs ? controller.options.indentSize : s.size, useTabs: s.useTabs);

  // ── 북마크 (S-06) ────────────────────────────────────

  /// 북마크한 줄 (실제 줄 번호, 0부터, 오름차순). 접기와 상관없다.
  List<int> get bookmarks => _bookmarks.keys.toList()..sort();

  /// 실제 줄 → 그 줄의 편집기 줄 객체 (편집 뒤 그 줄을 다시 찾는 데 쓴다. 접혀 있으면 null).
  final Map<int, CodeLine?> _bookmarks = {};

  /// 북마크가 바뀌면 알린다 (줄 번호 칸이 다시 그린다).
  Listenable get bookmarkChanges => _bookmarkChanges;
  final _bookmarkChanges = _Edits();

  bool isBookmarked(int realLine) => _bookmarks.containsKey(realLine);

  void toggleBookmark(int realLine) {
    if (_bookmarks.remove(realLine) == null) _bookmarks[realLine] = _lineObject(controller.codeLines, realLine);
    _bookmarkChanges.fire();
  }

  void clearBookmarks() {
    if (_bookmarks.isEmpty) return;
    _bookmarks.clear();
    _bookmarkChanges.fire();
  }

  /// 세션에서 되살린 북마크. 없는 줄은 뺀다.
  void restoreBookmarks(Iterable<int> lines) {
    final count = controller.codeLines.lineCount;
    _bookmarks
      ..clear()
      ..addAll({
        for (final l in lines)
          if (l >= 0 && l < count) l: _lineObject(controller.codeLines, l),
      });
    _bookmarkChanges.fire();
  }

  /// [fromReal] 다음(또는 [backwards] 면 앞)의 북마크. 끝에 닿으면 처음으로 돈다. 없으면 null.
  int? nextBookmark(int fromReal, {bool backwards = false}) {
    final all = bookmarks;
    if (all.isEmpty) return null;
    if (backwards) {
      for (final b in all.reversed) {
        if (b < fromReal) return b;
      }
      return all.last;
    }
    for (final b in all) {
      if (b > fromReal) return b;
    }
    return all.first;
  }

  /// 접혀 있지 않으면 실제 줄의 줄 객체.
  static CodeLine? _lineObject(CodeLines lines, int real) =>
      lines.lineCount == lines.length && real < lines.length ? lines[real] : null;

  /// 편집 뒤 북마크를 옮긴다 (편집기에 줄 표시 기능이 없어 여기서 맞춘다).
  /// 1. 그 줄을 고치지 않았으면 같은 줄 객체를 편집 둘레에서 찾아 따라간다.
  /// 2. 못 찾으면 줄 수로: 편집한 줄 뒤는 늘거나 준 줄 수만큼 옮기고, 지운 줄의 북마크는 없앤다.
  ///    줄 맨 앞에서 Enter 를 쳤으면(그 줄 글이 아래로 내려가면) 그 줄의 북마크도 내려간다.
  void _followEdit(CodeLines before, CodeLines after) {
    final pre = controller.preValue;
    final oldCount = before.lineCount, newCount = after.lineCount;
    final delta = newCount - oldCount;
    final unfolded = after.lineCount == after.length && before.lineCount == before.length;
    final preSel = pre?.selection ?? controller.selection;
    final at = preSel.startIndex < controller.selection.startIndex
        ? preSel.startIndex
        : controller.selection.startIndex;
    final editLine = unfolded ? at : realLineOf(after, at);
    final atLineStart = preSel.isCollapsed && preSel.startOffset == 0 && preSel.startIndex == editLine;
    final moved = <int, CodeLine?>{};
    for (final MapEntry(key: b, value: object) in _bookmarks.entries) {
      int? next;
      if (unfolded && object != null) {
        for (final j in {b + delta, b, b - 1, b + 1}) {
          if (j >= 0 && j < after.length && identical(after[j], object)) {
            next = j;
            break;
          }
        }
      }
      if (next == null) {
        if (b < editLine || (b == editLine && !(delta > 0 && atLineStart))) {
          next = b;
        } else if (delta >= 0) {
          next = b + delta;
        } else {
          next = b <= editLine - delta ? null : b + delta;
        }
      }
      if (next != null && next >= 0 && next < newCount) moved[next] = _lineObject(after, next);
    }
    _bookmarks
      ..clear()
      ..addAll(moved);
    _bookmarkChanges.fire();
  }

  /// 단어 자동 완성(E-08)의 후보: 문서 안 낱말. 처음 물을 때 만들기 시작하고(그동안은 비어 있다), 그 뒤로는 입력이
  /// 멈추면 다시 만든다 — 자동 완성을 쓰지 않는 문서는 비용이 없다. 큰 글은 다른 isolate 에서. 큰 파일은 비어 있다.
  WordIndex get words {
    if (!_wordsUsed) {
      _wordsUsed = true;
      _scheduleWords(Duration.zero);
    }
    return _words;
  }

  WordIndex _words = WordIndex.empty;
  bool _wordsUsed = false;
  Timer? _wordsTimer;
  bool _disposed = false;

  void _scheduleWords(Duration delay) {
    _wordsTimer?.cancel();
    _wordsTimer = Timer(delay, () async {
      final text = controller.text;
      if (text.length > DocumentLimits.largeBytes) {
        _words = WordIndex.empty;
        return;
      }
      final index = text.length > 200 * 1024
          ? await Isolate.run(() => WordIndex.fromText(text))
          : WordIndex.fromText(text);
      if (!_disposed) _words = index;
    });
  }

  late final CodeFindController find = CodeFindController(controller)
    ..regExpBuilder = findRegExp
    ..replacementBuilder = findReplacement;

  /// 편집기의 포커스. 줄 이동·찾기를 닫은 뒤 편집기로 돌아갈 때 쓴다.
  final FocusNode focusNode = FocusNode(debugLabel: 'editor');

  /// 편집기의 스크롤. 배율을 바꿀 때 위치를 지키는 데 쓴다.
  final CodeScrollController scroll = CodeScrollController();

  /// 접기 제어 (V-02). 편집기가 화면에 올라온 뒤에 채워진다.
  CodeChunkController? get chunks => _chunks;
  CodeChunkController? _chunks;
  set chunks(CodeChunkController? value) {
    if (identical(value, _chunks)) return;
    _chunks?.removeListener(_applyRestoredFolds);
    _chunks = value;
    if (restoreFolds != null) value?.addListener(_applyRestoredFolds);
  }

  /// 세션에서 되살린 접힌 줄 (실제 줄 번호). 편집기의 접기 분석이 처음 구간을 내면 접고 지운다.
  /// 그 전에 앱을 닫으면 그대로 다시 세션에 남는다.
  List<int>? restoreFolds;

  void _applyRestoredFolds() {
    final c = _chunks;
    final folds = restoreFolds;
    if (c == null || folds == null || c.value.isEmpty) return;
    c.removeListener(_applyRestoredFolds);
    // 분석이 끝난 알림 안에서 바로 접지 않는다 (그리는 중일 수 있다). 접은 뒤에야 restoreFolds 를 지운다:
    // 스크롤 복원이 그것을 보고 기다린다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 그 사이 편집기가 접기 제어를 바꿨으면 새 것에 이미 걸려 있다 (setter). 거기서 한다.
      if (!identical(c, _chunks)) return;
      restoreFolds = null;
      final starts = {
        for (final chunk in c.value)
          if (chunk.canCollapse) chunk.index,
      };
      // 뒤에서부터 접어야 앞 구간의 줄 번호가 밀리지 않는다. 그 사이 파일이 바뀌어 없는 구간은 건너뛴다.
      for (final line in folds.reversed) {
        if (starts.contains(line)) c.collapse(line);
      }
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  /// 디스크의 파일. 이름 없는 새 문서면 null.
  String? path;

  /// 이름 없는 문서의 번호 ("새 문서 2"). 파일이 있으면 null.
  int? untitledNumber;

  TextFormat format;
  ReadOnlyReason? readOnly;

  /// 바이너리이거나 해석에 실패해, 편집기의 글을 저장하면 원본 바이트를 잃는 문서.
  bool get lossy => readOnly == ReadOnlyReason.binary || readOnly == ReadOnlyReason.undecodable;

  /// 읽기 전용을 켜고 끌 수 있는지 (F-08): 고칠 수 있는 문서이거나, 풀 수 있는 이유로 읽기 전용일 때.
  bool get canToggleReadOnly => readOnly == null || readOnly!.canUnlock;

  /// 직접 잠그거나 푼다. 쓰기 권한이 없는 파일도 풀 수 있다 (저장은 다른 이름으로).
  void toggleReadOnly() {
    if (!canToggleReadOnly) return;
    readOnly = readOnly == null ? ReadOnlyReason.locked : null;
    notifyListeners();
  }

  bool mixedLineEndings;
  bool longLines;
  DateTime? diskModified;
  int? diskLength;

  /// false 면 인코딩을 추측했다. 상태 줄이 알리고 다른 인코딩으로 다시 열 수 있게 한다.
  bool encodingConfident;

  late FileLanguage _language;
  bool _languageChosen = false;

  /// 구문 강조 언어. 사용자가 고르지 않았으면 파일 이름·첫 줄로 정한다 (V-01).
  FileLanguage get language => _language;

  ViewMode _viewMode = ViewMode.edit;

  /// 보기 방식 (W-01, viewers/viewer.dart). 보일 뷰어가 없는 문서(언어를 바꾼 경우 등)는 늘 편집.
  ViewMode get viewMode => viewOnly ? ViewMode.view : (viewerFor(this) == null ? ViewMode.edit : _viewMode);

  /// 뷰어만 보는 중인지.
  bool get preview => viewMode == ViewMode.view;

  bool get hasViewer => viewerFor(this) != null;

  void setViewMode(ViewMode mode) {
    if (mode == _viewMode) return;
    _viewMode = mode;
    notifyListeners();
  }

  /// 편집 ↔ 보기. 나란히 보던 중이면 보기로.
  void togglePreview() {
    if (!hasViewer || viewOnly) return;
    setViewMode(_viewMode == ViewMode.view ? ViewMode.edit : ViewMode.view);
  }

  /// 편집 ↔ 나란히. 보기만 하던 중이면 나란히로.
  void toggleSplitPreview() {
    if (!hasViewer || viewOnly) return;
    setViewMode(_viewMode == ViewMode.split ? ViewMode.edit : ViewMode.split);
  }

  /// 사용자가 직접 고른 언어의 id. 고르지 않았으면(판별한 언어면) null — 세션·백업은 이것만 남긴다.
  String? get chosenLanguageId => _languageChosen ? _language.id : null;

  /// 사용자가 언어를 골랐다. 다른 이름으로 저장해도 바꾸지 않는다.
  void chooseLanguage(FileLanguage language) {
    _languageChosen = true;
    if (identical(language, _language)) return;
    _language = language;
    notifyListeners();
  }

  /// 저장할 인코딩·줄끝을 바꿨다. 글은 그대로지만 디스크와 달라지므로 "수정됨"이 된다 (C-04, C-07).
  void changeFormat(TextFormat next) {
    if (next == format) return;
    format = next;
    _formatChanged = true;
    mixedLineEndings = false;
    encodingConfident = true;
    notifyListeners();
  }

  bool _formatChanged = false;

  /// 글이 바뀔 때마다 알린다 (커서 이동은 빼고). 백업 예약에 쓴다.
  Listenable get edits => _edits;
  final _edits = _Edits();

  /// 세션에서 되살린 커서를 편집기가 처음 그려질 때 화면 가운데로 보여야 하는지. 스크롤 위치가 없는 예전 세션에서만 쓴다.
  bool revealCursor = false;

  /// 세션에서 되살린 맨 위 줄. 편집기가 처음 그려질 때 그 줄로 스크롤하고 지운다 (되살릴 때는 접힌 곳이 없어 실제 줄 = 표시 줄).
  int? restoreTopLine;

  /// 편집기가 지금 그린 줄 목록 (편집 화면이 넣는다). 편집기를 닫아도 마지막 값이 남아 다른 탭으로 옮겨도 위치를 기억한다.
  CodeIndicatorValueNotifier? indicator;

  /// 맨 위에 보이는 줄의 표시 번호 (접혀 있으면 실제 줄과 다르다). 그린 줄 가운데 반 넘게 보이는 첫 줄이다:
  /// 편집기는 위쪽에 몇 픽셀만 걸친 줄도 그린다.
  int get topIndex {
    if (restoreTopLine case final line?) return line;
    final paragraphs = indicator?.value?.paragraphs;
    if (paragraphs == null || paragraphs.isEmpty) return 0;
    // 줄 위치는 화면(편집 영역) 기준이다.
    for (final p in paragraphs) {
      if (p.bottom - p.height / 2 > 0) return p.index;
    }
    return paragraphs.last.index;
  }

  CodeLines? _saved;
  late CodeLines _seen;
  bool _dirty = false;

  bool get dirty => _dirty || _formatChanged || _saved == null || external == ExternalChange.deleted;

  /// 앱 밖에서 일어난 디스크 변화 (F-06). [Workspace.checkDisk] 가 정한다.
  ExternalChange external = ExternalChange.none;

  /// [ExternalChange.modified] 로 표시한 때의 디스크 상태. 같은 변화를 매번 다시 읽지 않으려고 둔다.
  ({DateTime modified, int length})? externalStamp;
  bool get isUntitled => path == null;

  /// 파일 이름 (경로 없이). 이름 없는 문서면 null — 화면이 번역된 이름을 붙인다.
  String? get fileName => path?.split(RegExp(r'[/\\]')).last;

  void _onEdit() {
    final lines = controller.codeLines;
    if (identical(lines, _seen)) return;
    final previous = _seen;
    _seen = lines;
    if (_bookmarks.isNotEmpty) _followEdit(previous, lines);
    if (_onlyFolded(previous, lines)) {
      // 접기·펴기는 글을 바꾸지 않는다: 수정됨도, 백업도 아니다. 깨끗했으면 새 모양을 기준으로 삼는다.
      if (identical(previous, _saved)) _saved = lines;
      return;
    }
    final next = !identical(lines, _saved);
    final changed = next != _dirty;
    _dirty = next;
    // dirty 를 먼저 바꾼 뒤 알린다: 듣는 쪽(백업 예약)이 새 상태를 본다.
    _edits.fire();
    if (_wordsUsed) _scheduleWords(const Duration(milliseconds: 400));
    if (changed) notifyListeners();
  }

  /// 접기·펴기만 했는지. 접으면 보이는 줄 수만 바뀌고 전체 줄 수·글자 수는 그대로다. 그때만 글을 끝까지 비교한다
  /// (입력으로는 보이는 줄 수가 바뀌지 않거나 전체 줄 수도 함께 바뀌므로, 입력마다 비교하지 않는다).
  static bool _onlyFolded(CodeLines a, CodeLines b) {
    if (a.length == b.length || a.lineCount != b.lineCount) return false;
    final x = _flat(a).iterator, y = _flat(b).iterator;
    while (true) {
      final more = x.moveNext();
      if (more != y.moveNext()) return false;
      if (!more) return true;
      if (x.current != y.current) return false;
    }
  }

  /// 접힌 줄까지 펼친 모든 줄. 조각(segment) 단위로 돈다: lines[i] 는 조각을 처음부터 찾아 큰 문서에서 느리다.
  static Iterable<String> _flat(CodeLines lines) sync* {
    for (final segment in lines.segments) {
      for (final line in segment) {
        yield* line.flat();
      }
    }
  }

  /// [lines] 의 글(LF). [sliceLines] 줄마다 UI 에 차례를 넘긴다 — 백업처럼 기다려도 되는 곳에 쓴다.
  static Future<String> textInSlices(CodeLines lines, {int sliceLines = 20000}) async {
    final buffer = StringBuffer();
    var count = 0;
    for (final text in _flat(lines)) {
      if (count > 0) buffer.write('\n');
      buffer.write(text);
      if (++count % sliceLines == 0) await Future<void>.delayed(Duration.zero);
    }
    return buffer.toString();
  }

  /// 저장했다. 디스크에 쓴 글([written])과 형식([writtenFormat])이 새 기준이 된다. 쓰는 동안 입력했으면 문서는
  /// 계속 수정된 상태다. 주지 않으면 지금 것을 쓴 것으로 본다.
  void markSaved(Saved result, {CodeLines? written, TextFormat? writtenFormat}) {
    final renamed = path != result.path;
    path = result.path;
    untitledNumber = null;
    // 읽지 못한 글을 새 파일로 저장했다: 이제 디스크의 글과 화면의 글이 같으니 고칠 수 있다.
    if (readOnly == ReadOnlyReason.undecodable) {
      final huge = controller.text.split('\n').any((line) => line.length > DocumentLimits.hugeLine);
      readOnly = huge ? ReadOnlyReason.lineTooLong : null;
      encodingConfident = true;
    }
    _formatChanged = writtenFormat != null && writtenFormat != format;
    mixedLineEndings = false;
    if (renamed && !_languageChosen) {
      _language = FileLanguage.of(
        path,
        firstLine: controller.codeLines.length > 0 ? controller.codeLines[0].text : null,
      );
    }
    _syncedWithDisk(result.modified, result.byteLength);
    final now = controller.codeLines;
    final saved = written ?? now;
    _seen = now;
    // 쓰는 동안 접기만 했으면 지금 모양을 기준으로 삼는다.
    final same = identical(saved, now) || _onlyFolded(saved, now);
    _saved = same ? now : saved;
    _dirty = !same;
    notifyListeners();
  }

  /// 디스크의 새 글로 바꾼다 (고치지 않았거나, 사용자가 디스크 쪽을 골랐다). 편집기에서 실행 취소할 수 있다.
  void reloadFrom(LoadedDocument loaded) {
    controller.text = loaded.text;
    format = loaded.format;
    // 직접 잠근 것은 다시 읽어도 남긴다.
    readOnly = readOnly == ReadOnlyReason.locked && loaded.readOnly == null ? ReadOnlyReason.locked : loaded.readOnly;
    mixedLineEndings = loaded.decoded.lines.mixed;
    longLines = loaded.hasLongLines;
    encodingConfident = loaded.decoded.confident;
    _syncedWithDisk(loaded.modified, loaded.byteLength);
    _saved = controller.codeLines;
    _seen = _saved!;
    _dirty = false;
    _formatChanged = false;
    notifyListeners();
  }

  /// 디스크의 글이 지금 글과 같다 (수정 시각만 바뀌었거나, 지워졌던 파일이 그대로 돌아왔다).
  void sameAsDisk(DateTime modified, int length) {
    _syncedWithDisk(modified, length);
    notifyListeners();
  }

  /// 디스크가 바뀌었지만 내 글을 남긴다. 다음 저장은 묻지 않고 덮어쓴다.
  void keepMine() {
    final stamp = externalStamp;
    if (stamp != null) {
      diskModified = stamp.modified;
      diskLength = stamp.length;
    }
    external = ExternalChange.none;
    externalStamp = null;
    notifyListeners();
  }

  void markExternal(ExternalChange change, {({DateTime modified, int length})? stamp}) {
    if (external == change && externalStamp == stamp) return;
    external = change;
    externalStamp = stamp;
    notifyListeners();
  }

  void _syncedWithDisk(DateTime modified, int length) {
    diskModified = modified;
    diskLength = length;
    external = ExternalChange.none;
    externalStamp = null;
  }

  @override
  void dispose() {
    _wordsTimer?.cancel();
    compare?.dispose();
    _disposed = true;
    controller.removeListener(_onEdit);
    try {
      _chunks?.removeListener(_applyRestoredFolds);
    } on Object {
      // 편집기가 먼저 버렸다.
    }
    // 탭을 닫으면 편집기 위젯은 다음 프레임에야 사라진다. 그때까지 위젯이 쥔 포커스·컨트롤러를 버리지 않는다.
    if (focusNode.context != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _release());
      SchedulerBinding.instance.ensureVisualUpdate();
    } else {
      _release();
    }
    super.dispose();
  }

  void _release() {
    find.dispose();
    focusNode.dispose();
    scroll.verticalScroller.dispose();
    scroll.horizontalScroller.dispose();
    controller.dispose();
    _edits.dispose();
  }
}

class _Edits extends ChangeNotifier {
  void fire() => notifyListeners();
}

/// 문서 안 찾기 줄(Q-01·Q-02·Q-03)도 폴더 찾기와 같은 규칙: 단어 단위·`\w` 는 한글 포함(결정 20), `^`·`$` 는 줄마다.
/// 찾기 isolate 로 보내므로 최상위 함수다. 틀린 정규식은 [FormatException] — 포크가 "결과 없음"으로 받는다.
RegExp? findRegExp(CodeFindOption o) =>
    SearchQuery(o.pattern, caseSensitive: o.caseSensitive, regex: o.regex, wholeWord: o.wholeWord).compile();

/// 바꿀 글의 `$1`·`$&`·`\n` 등 (정규식일 때만).
String findReplacement(Match match, String replacement, CodeFindOption o) =>
    expandReplacement(replacement, match, regex: o.regex);
