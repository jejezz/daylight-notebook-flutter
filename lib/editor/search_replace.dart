// 열린 문서에서 찾기·바꾸기 (FEATURES.md Q-05, 그리고 Q-06 에서 열려 있는 파일). 디스크가 아니라 편집기의 글을 쓴다 —
// 저장하지 않은 편집도 찾고, 바꾸기는 한 번에 되돌릴 수 있고(실행 취소 한 번), 저장은 사용자가 한다.

import 'dart:isolate';

import 'package:re_editor/re_editor.dart';

import '../core/document/document_io.dart';
import '../core/search/folder_search.dart';
import '../core/search/search_query.dart';
import '../core/search/text_search.dart';
import 'editor_document.dart';

/// [doc] 의 글에서 찾는다. 없으면 null. 큰 문서는 다른 isolate 에서.
Future<FileHits?> searchOpenDocument(
  EditorDocument doc,
  SearchQuery query, {
  required String relative,
  int limit = 100000,
}) async {
  final text = doc.controller.text;
  final q = query.toJson();
  final (hits, n, _) = text.length > DocumentLimits.isolateBytes
      ? await Isolate.run(() => findInText(text, SearchQuery.fromJson(q).compile(), limit: limit))
      : findInText(text, query.compile(), limit: limit);
  if (n == 0) return null;
  return FileHits(
    path: doc.path ?? '',
    relative: relative,
    format: doc.format,
    hits: hits,
    matches: n,
    modified: doc.diskModified ?? DateTime.fromMicrosecondsSinceEpoch(0),
    length: doc.diskLength ?? 0,
    documentId: doc.id,
  );
}

/// 접힌 곳을 모두 편다. 편집기가 아직 화면에 없어도 된다 (접기 제어 없이 컨트롤러로).
void _unfold(CodeLineEditingController c) {
  for (var guard = 0; guard < 100000 && c.codeLines.lineCount != c.codeLines.length; guard++) {
    final lines = c.codeLines;
    var i = lines.length - 1;
    while (i >= 0 && !lines[i].chunkParent) {
      i--;
    }
    if (i < 0) return;
    c.expandChunk(i);
  }
}

/// [doc] 의 일치를 모두 바꾸고 바꾼 수를 돌려준다. 실행 취소 한 번으로 되돌린다. 접힌 곳은 먼저 편다.
int replaceInDocument(EditorDocument doc, SearchQuery query, String template) {
  final c = doc.controller;
  _unfold(c);
  final text = c.text;
  final edits = <(int start, int end, String replacement)>[
    for (final m in query.compile().allMatches(text))
      if (m.end > m.start) (m.start, m.end, expandReplacement(template, m, regex: query.regex)),
  ];
  if (edits.isEmpty) return 0;

  // 첫 일치부터 마지막 일치까지를 한 번에 바꾼다: 편집 한 번 = 실행 취소 한 번. (일치마다 replaceSelection 을 부르면
  // 포크의 실행 취소 기록이 새 문서에서 둘로 갈라진다.) 일치는 문서 전체에서 찾았으므로 앞뒤를 보는 정규식도 맞다.
  final first = edits.first.$1, last = edits.last.$2;
  final region = StringBuffer();
  var at = first;
  for (final (start, end, replacement) in edits) {
    region
      ..write(text.substring(at, start))
      ..write(replacement);
    at = end;
  }
  (int, int) position(int offset) {
    if (offset == 0) return (0, 0);
    final before = text.lastIndexOf('\n', offset - 1);
    var line = 0;
    for (var i = text.indexOf('\n'); i >= 0 && i < offset; i = text.indexOf('\n', i + 1)) {
      line++;
    }
    return (line, offset - before - 1);
  }

  final (l0, c0) = position(first);
  final (l1, c1) = position(last);
  c.runRevocableOp(() {
    c.replaceSelection(
      region.toString(),
      CodeLineSelection(baseIndex: l0, baseOffset: c0, extentIndex: l1, extentOffset: c1),
    );
  });
  return edits.length;
}
