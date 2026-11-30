// 뷰어를 보이는 칸 (W-01). 보기(뷰어만)일 때는 그 순간의 글을, 나란히 볼 때는 입력이 멈춘 뒤의 글을 보인다.
// 나란히 볼 때는 편집기와 스크롤을 맞춘다: 어느 쪽을 굴려도 다른 쪽이 같은 비율만큼 간다. 줄 단위로 맞추려면 뷰어가
// 원문 줄과 그린 위치의 짝을 알아야 해서(Markdown 패키지가 주지 않는다) 비율로 맞춘다 — 긴 표·그림이 있으면 어긋난다.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../editor/editor_document.dart';
import 'viewer.dart';

class ViewerPane extends StatefulWidget {
  const ViewerPane({super.key, required this.document, required this.viewer, this.editorScroll});

  final EditorDocument document;
  final TextViewer viewer;

  /// 나란히 볼 때 편집기의 세로 스크롤. 있으면 글을 따라가고 스크롤을 맞춘다.
  final ScrollController? editorScroll;

  /// 입력이 멈춘 뒤 다시 그리기까지.
  static const debounce = Duration(milliseconds: 300);

  @override
  State<ViewerPane> createState() => _ViewerPaneState();
}

class _ViewerPaneState extends State<ViewerPane> {
  late String _text = widget.document.controller.text;
  Timer? _timer;
  ScrollController? _scroll;
  bool _syncing = false;

  bool get _live => widget.editorScroll != null;

  @override
  void initState() {
    super.initState();
    if (_live) {
      widget.document.controller.addListener(_onEdit);
      _scroll = ScrollController()..addListener(_fromViewer);
      widget.editorScroll!.addListener(_fromEditor);
      // 처음 열 때 편집기가 보던 곳에서 시작한다.
      WidgetsBinding.instance.addPostFrameCallback((_) => _fromEditor());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_live) {
      widget.document.controller.removeListener(_onEdit);
      widget.editorScroll!.removeListener(_fromEditor);
    }
    _scroll?.dispose();
    super.dispose();
  }

  void _onEdit() {
    _timer?.cancel();
    _timer = Timer(ViewerPane.debounce, () {
      if (!mounted) return;
      final text = widget.document.controller.text;
      if (text != _text) setState(() => _text = text);
    });
  }

  /// 둘이 잠깐 붙어 있을 수 있다 (탭을 옮길 때): 마지막 것.
  static ScrollPosition? _position(ScrollController c) => c.hasClients ? c.positions.last : null;

  static double _fraction(ScrollPosition p) =>
      p.maxScrollExtent <= 0 ? 0 : (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);

  void _follow(ScrollController from, ScrollController to) {
    if (_syncing) return;
    final a = _position(from), b = _position(to);
    if (a == null || b == null || !a.hasContentDimensions || !b.hasContentDimensions) return;
    final target = _fraction(a) * b.maxScrollExtent;
    if ((target - b.pixels).abs() < 0.5) return;
    _syncing = true;
    b.jumpTo(target);
    _syncing = false;
  }

  void _fromEditor() => _follow(widget.editorScroll!, _scroll!);

  void _fromViewer() => _follow(_scroll!, widget.editorScroll!);

  @override
  Widget build(BuildContext context) => widget.viewer.build(context, widget.document, _text, scroll: _scroll);
}
