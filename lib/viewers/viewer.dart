// 뷰어 등록부 (PLAN.md §4.2, FEATURES.md W-01~07, M3). 글 문서를 편집기 말고 다른 모양으로 보이는 것들.
// 뷰어는 "이 문서를 보일 수 있는지"와 "그리기"만 가진다. 새 뷰어는 [textViewers] 에 한 줄로 붙인다.
// 무거운 준비(패키지 초기화 등)는 build 가 처음 불릴 때 한다 — 등록만으로 시작 시간이 늘지 않게 (M3 완료 조건).
//
// 문서마다 보기 방식([ViewMode])이 있다: 편집, 보기(뷰어만), 나란히(편집기와 뷰어). 이진 파일 뷰어(이미지·Hex)는
// 글이 아니라 바이트를 받으므로 이후 단계에서 따로 붙인다.

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

import '../editor/editor_document.dart';
import '../editor/folding.dart';
import '../editor/huge_file.dart';
import '../core/document/text_format.dart';
import 'compare_view.dart';
import 'csv_view.dart';
import 'hex_view.dart';
import 'huge_text_view.dart';
import 'image_view.dart';
import 'markdown_view.dart';
import 'structure_view.dart';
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

/// 비교 (W-07): 비교 탭.
class CompareViewer implements TextViewer {
  const CompareViewer();

  @override
  String get id => 'compare';

  @override
  bool canView(EditorDocument doc) => doc.compare != null;

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) =>
      CompareView(key: ValueKey('${doc.id}#compare'), data: doc.compare!);
}

/// 초대형 글 (W-09): 50 MB 넘는 글 파일. 파일에서 직접 읽는다.
class HugeTextViewer implements TextViewer {
  const HugeTextViewer();

  @override
  String get id => 'huge';

  @override
  bool canView(EditorDocument doc) => doc.huge != null && doc.path != null;

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) => HugeTextView(
    key: ValueKey('${doc.id}#huge'),
    path: doc.path!,
    file: doc.huge!,
    length: doc.diskLength ?? 0,
    modified: doc.diskModified,
  );
}

/// 로그 (W-08): `.log`·`.out` 글 문서를 👁 로 초대형 보기와 같은 화면에 — 따라가기·필터·레벨 색.
/// 디스크의 파일을 읽으므로 저장하지 않은 고침은 보이지 않는다.
class LogViewer implements TextViewer {
  const LogViewer();

  @override
  String get id => 'log';

  static final _files = Expando<HugeFile>('log-file');

  @override
  bool canView(EditorDocument doc) {
    final p = doc.path?.toLowerCase();
    return !doc.viewOnly && p != null && (p.endsWith('.log') || p.endsWith('.out'));
  }

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) {
    final format = doc.format;
    final bom = !format.bom
        ? 0
        : format.encoding == TextEncoding.utf8
        ? 3
        : 2;
    final file = _files[doc] ??= HugeFile(format.encoding, bomLength: bom);
    return HugeTextView(
      key: ValueKey('${doc.id}#log'),
      path: doc.path!,
      file: file,
      length: doc.diskLength ?? File(doc.path!).lengthSync(),
      modified: doc.diskModified,
      log: true,
    );
  }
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

/// JSON·XML 트리 (W-06). XML 강조를 쓰는 HTML·Vue 는 닫지 않는 태그가 흔해 빼고, 주석이 있는 `.jsonc` 도 뺀다.
class StructureViewer implements TextViewer {
  const StructureViewer();

  @override
  String get id => 'tree';

  static StructureFormat? formatOf(EditorDocument doc) {
    if (doc.viewOnly) return null;
    final p = doc.path?.toLowerCase() ?? '';
    final ext = p.contains('.') ? p.substring(p.lastIndexOf('.') + 1) : '';
    return switch (doc.language.id) {
      'json' when ext != 'jsonc' => StructureFormat.json,
      'xml' when !const {'html', 'htm', 'xhtml', 'vue', 'svg'}.contains(ext) => StructureFormat.xml,
      _ => null,
    };
  }

  @override
  bool canView(EditorDocument doc) => formatOf(doc) != null;

  @override
  Widget build(BuildContext context, EditorDocument doc, String text, {ScrollController? scroll}) => StructureView(
    key: ValueKey('${doc.id}#tree'),
    text: text,
    format: formatOf(doc)!,
    onReveal: (offset) => revealOffset(doc, text, offset),
  );
}

/// 편집기의 [offset](그 글 [text] 안의 자리)으로 간다: 보기만 하던 중이면 편집으로, 접혀 있으면 펴고, 가운데에 보인다.
void revealOffset(EditorDocument doc, String text, int offset) {
  final before = text.substring(0, offset.clamp(0, text.length));
  final line = '\n'.allMatches(before).length;
  final column = before.length - (before.lastIndexOf('\n') + 1);
  if (doc.viewMode == ViewMode.view) doc.setViewMode(ViewMode.edit);
  final c = doc.controller;
  if (c.codeLines.length == 0) return;
  final l = revealLine(c, doc.chunks, line.clamp(0, c.codeLines.lineCount - 1)).clamp(0, c.codeLines.length - 1);
  final at = column.clamp(0, c.codeLines[l].length);
  c.selection = CodeLineSelection.collapsed(index: l, offset: at);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    c.makeCursorCenterIfInvisible();
    doc.focusNode.requestFocus();
  });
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
const List<TextViewer> textViewers = [
  CompareViewer(),
  HugeTextViewer(),
  HexViewer(),
  ImageViewer(),
  CsvViewer(),
  LogViewer(),
  SvgViewer(),
  StructureViewer(),
  MarkdownViewer(),
];

/// [doc] 을 보일 뷰어. 없으면 null — 편집만 한다.
TextViewer? viewerFor(EditorDocument doc) {
  for (final v in textViewers) {
    if (v.canView(doc)) return v;
  }
  return null;
}
