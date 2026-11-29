// 폴더에서 바꾸기 — 디스크 파일 쪽 (FEATURES.md Q-06). 열린 문서는 편집기에서 바꾼다 (lib/editor/search_replace.dart).
//
// 파일마다:
// 1. 찾은 뒤 바뀌었으면(수정 시각·크기) 건너뛴다 — 찾을 때 본 글과 다른 글을 바꾸지 않는다.
// 2. 문서를 열 때와 같은 규칙으로 다시 읽어(인코딩 판별) 바꾸고, 같은 인코딩·BOM·줄끝으로 쓴다.
//    줄끝이 섞인 파일은 많은 쪽으로 맞춰진다 (편집기에서 저장할 때와 같다).
// 3. 그 인코딩으로 쓸 수 없는 글자가 생기면(CP949 에 이모지 등) 건너뛴다.
// 4. 저장은 문서 저장과 같은 안전한 쓰기(safe_write.dart): 원본 복사본을 앱 데이터에 두고 제자리에 쓴다.
//
// 다른 isolate 에서 한다. 되돌릴 수 없다 — 화면이 먼저 확인을 받는다.

import 'dart:io';
import 'dart:isolate';

import '../document/safe_write.dart';
import '../document/text_codec.dart';
import 'search_query.dart';

/// 바꿀 파일 하나와 찾을 때 본 디스크 상태.
class ReplaceTarget {
  const ReplaceTarget({required this.path, required this.modified, required this.length});

  final String path;
  final DateTime modified;
  final int length;
}

enum ReplaceStatus { replaced, changedOnDisk, unencodable, noMatches, failed }

class FileReplaceResult {
  const FileReplaceResult(this.path, this.status, {this.count = 0, this.message});

  final String path;
  final ReplaceStatus status;

  /// 바꾼 개수.
  final int count;
  final String? message;
}

/// [targets] 의 파일에서 [query] 의 일치를 [template] 로 바꾼다. 저장 복사본은 [copiesDir] 에 둔다.
Future<List<FileReplaceResult>> replaceInFiles(
  List<ReplaceTarget> targets,
  SearchQuery query,
  String template, {
  required String copiesDir,
}) {
  final paths = [for (final t in targets) t.path];
  final modified = [for (final t in targets) t.modified.microsecondsSinceEpoch];
  final lengths = [for (final t in targets) t.length];
  final q = query.toJson();
  return Isolate.run(() async {
    final query = SearchQuery.fromJson(q);
    final re = query.compile();
    final copies = SaveCopies(Directory(copiesDir));
    final out = <FileReplaceResult>[];
    for (var i = 0; i < paths.length; i++) {
      out.add(await _replaceOne(paths[i], modified[i], lengths[i], re, template, query.regex, copies));
    }
    return out;
  });
}

Future<FileReplaceResult> _replaceOne(
  String path,
  int modified,
  int length,
  RegExp re,
  String template,
  bool regex,
  SaveCopies copies,
) async {
  try {
    final file = File(path);
    final stat = await file.stat();
    if (stat.type == FileSystemEntityType.notFound ||
        stat.modified.microsecondsSinceEpoch != modified ||
        stat.size != length) {
      return FileReplaceResult(path, ReplaceStatus.changedOnDisk);
    }
    final decoded = decodeText(await file.readAsBytes());
    if (decoded.problem != null) return FileReplaceResult(path, ReplaceStatus.failed, message: decoded.problem!.name);
    final (text, count) = replaceAllIn(decoded.text, re, template, regex: regex);
    if (count == 0) return FileReplaceResult(path, ReplaceStatus.noMatches);
    final encoded = encodeText(text, decoded.format);
    if (encoded.bytes == null) return FileReplaceResult(path, ReplaceStatus.unencodable);
    await writeFileSafely(path, encoded.bytes!, copies);
    return FileReplaceResult(path, ReplaceStatus.replaced, count: count);
  } on FileSystemException catch (e) {
    return FileReplaceResult(path, ReplaceStatus.failed, message: e.osError?.message ?? e.message);
  }
}
