// 뷰어 등록부 (PLAN.md §4.2, FEATURES.md W-01~07, M3). 글 문서를 편집기 말고 다른 모양으로 보이는 것들.
// 뷰어는 "이 문서를 보일 수 있는지"와 "그리기"만 가진다. 새 뷰어는 [textViewers] 에 한 줄로 붙인다.
// 무거운 준비(패키지 초기화 등)는 build 가 처음 불릴 때 한다 — 등록만으로 시작 시간이 늘지 않게 (M3 완료 조건).
//
// 문서마다 보기 방식([ViewMode])이 있다: 편집, 보기(뷰어만), 나란히(편집기와 뷰어). 이진 파일 뷰어(이미지·Hex)는
// 글이 아니라 바이트를 받으므로 이후 단계에서 따로 붙인다.

import 'dart:io';

import 'package:flutter/widgets.dart';

import '../editor/editor_document.dart';
import 'csv_view.dart';
import 'hex_view.dart';
import 'image_view.dart';
import 'markdown_view.dart';
import 'svg_view.dart';

enum ViewMode { edit, view, split }

abstract interface class TextViewer {
  /// 바뀌지 않는 이름 (세션에는 보기 방식만 남는다).
  String get id;

  bool canView(EditorDocument doc);

  /// [text] 는 줄끝을 LF 로 정리한 지금 글 (나란히 볼 때는 입력이 멈춘 뒤의 글). [scroll] 은 나란히 볼 때 편집기와
  /// 맞추는 스크롤 컨트롤러 — 뷰어의 세로 스크롤에 붙인다.
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll});
}

class MarkdownViewer implements TextViewer {
  const MarkdownViewer();

  @override
  String get id => 'markdown';

  @override
  bool canView(EditorDocument doc) => doc.language.id == 'markdown';

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) => MarkdownView(
    key: ValueKey('${doc.id}#markdown'),
    text: text,
    baseDir: doc.path == null ? null : File(doc.path!).parent.path,
    controller: scroll,
  );
}

/// 그림 파일 (W-02). 글이 없어 [text] 를 쓰지 않는다.
class ImageViewer implements TextViewer {
  const ImageViewer();

  @override
  String get id => 'image';

  @override
  bool canView(EditorDocument doc) => doc.image != null && doc.path != null;

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) =>
      ImageView(key: ValueKey('${doc.id}#image'), path: doc.path!, kind: doc.image!, modified: doc.diskModified);
}

/// Hex (W-04): 바이너리 파일, 또는 "Hex 로 보기"로 연 파일. 파일에서 직접 읽는다.
class HexViewer implements TextViewer {
  const HexViewer();

  @override
  String get id => 'hex';

  @override
  bool canView(EditorDocument doc) => doc.hex && doc.path != null;

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) =>
      HexView(key: ValueKey('${doc.id}#hex'), path: doc.path!, length: doc.diskLength ?? 0, modified: doc.diskModified);
}

/// CSV·TSV (W-05): 이름이 `.csv`·`.tsv`·`.tab` 인 글 문서.
class CsvViewer implements TextViewer {
  const CsvViewer();

  @override
  String get id => 'csv';

  static bool _isTsv(String path) => path.endsWith('.tsv') || path.endsWith('.tab');

  @override
  bool canView(EditorDocument doc) {
    final p = doc.path?.toLowerCase();
    return doc.image == null && !doc.hex && p != null && (p.endsWith('.csv') || _isTsv(p));
  }

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) =>
      CsvView(key: ValueKey('${doc.id}#csv'), text: text, preferTab: _isTsv(doc.path!.toLowerCase()), scroll: scroll);
}

/// SVG (W-03): 이름이 `.svg` 인 글 문서.
class SvgViewer implements TextViewer {
  const SvgViewer();

  @override
  String get id => 'svg';

  @override
  bool canView(EditorDocument doc) => doc.image == null && (doc.path?.toLowerCase().endsWith('.svg') ?? false);

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) =>
      SvgView(key: ValueKey('${doc.id}#svg'), text: text);
}

/// 등록된 뷰어. 앞의 것이 먼저.
const List<TextViewer> textViewers = [HexViewer(), ImageViewer(), CsvViewer(), SvgViewer(), MarkdownViewer()];

/// [doc] 을 보일 뷰어. 없으면 null — 편집만 한다.
TextViewer? viewerFor(EditorDocument doc) {
  for (final v in textViewers) {
    if (v.canView(doc)) return v;
  }
  return null;
}
