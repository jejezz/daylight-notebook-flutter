// 열려 있는 문서 하나 = 탭 하나 (PLAN.md §4.2 의 Document + Tab 을 M1 2단계 전까지 합쳐 둔 것).
//
// 수정 여부는 글 전체를 비교하지 않고 편집기의 줄 목록(CodeLines)이 저장 시점의 것과 같은 객체인지로 안다.
// 커서만 움직이면 줄 목록은 그대로다 (PLAN.md §3.2 P1). 실행 취소로 저장 시점의 모양에 돌아와도
// 새 객체면 "수정됨"으로 남을 수 있다 — 글을 더 비교하는 것은 P1 수정(M1 4단계)에서 정한다.

import 'package:flutter/foundation.dart';
import 'package:re_editor/re_editor.dart';

import '../core/document/document_io.dart';
import '../core/document/text_format.dart';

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
    bool startDirty = false,
  }) : assert((path == null) != (untitledNumber == null)),
       controller = CodeLineEditingController.fromText(text) {
    _seen = controller.codeLines;
    _saved = startDirty ? null : _seen;
    controller.addListener(_onEdit);
  }

  final String id;
  final CodeLineEditingController controller;

  /// 디스크의 파일. 이름 없는 새 문서면 null.
  String? path;

  /// 이름 없는 문서의 번호 ("새 문서 2"). 파일이 있으면 null.
  int? untitledNumber;

  TextFormat format;
  ReadOnlyReason? readOnly;
  bool mixedLineEndings;
  bool longLines;
  DateTime? diskModified;
  int? diskLength;

  CodeLines? _saved;
  late CodeLines _seen;
  bool _dirty = false;

  bool get dirty => _dirty || _saved == null;
  bool get isUntitled => path == null;

  /// 파일 이름 (경로 없이). 이름 없는 문서면 null — 화면이 번역된 이름을 붙인다.
  String? get fileName => path?.split(RegExp(r'[/\\]')).last;

  void _onEdit() {
    final lines = controller.codeLines;
    if (identical(lines, _seen)) return;
    _seen = lines;
    final next = !identical(lines, _saved);
    if (next != _dirty) {
      _dirty = next;
      notifyListeners();
    }
  }

  /// 저장했다. 지금 글이 새 기준이 된다.
  void markSaved(Saved result) {
    path = result.path;
    untitledNumber = null;
    diskModified = result.modified;
    diskLength = result.byteLength;
    _saved = controller.codeLines;
    _seen = _saved!;
    _dirty = false;
    notifyListeners();
  }

  @override
  void dispose() {
    controller.removeListener(_onEdit);
    controller.dispose();
    super.dispose();
  }
}
