// 문서 파일 읽기·저장. 크기 등급과 긴 줄 보호(PLAN.md §4.3), 저장 전 검사(C-06).

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'safe_write.dart';
import 'text_codec.dart';
import 'text_format.dart';

/// M0 실측으로 정한 한도 (PLAN.md §4.3, §8 결정 7). 엔진을 고친 뒤 다시 재서 여기만 바꾼다.
abstract final class DocumentLimits {
  /// 넘으면 [SizeClass.large]: 강조·접기·자동 완성을 끈다.
  static const largeBytes = 2 * 1024 * 1024;

  /// 넘으면 [SizeClass.huge]: 읽기 전용.
  static const hugeBytes = 50 * 1024 * 1024;

  /// 이보다 긴 줄이 있으면 한 줄 그리기 길이를 제한하고 줄 바꿈·강조를 끈다.
  static const longLine = 10000;

  /// 이보다 긴 줄이 있으면 읽기 전용 (제한이 없으면 5 MB 한 줄이 메모리 16 GB 를 쓴다).
  static const hugeLine = 1024 * 1024;

  /// 넘으면 해석을 다른 isolate 에서 한다.
  static const isolateBytes = 1024 * 1024;
}

enum SizeClass { normal, large, huge }

SizeClass sizeClassOf(int bytes) => bytes > DocumentLimits.hugeBytes
    ? SizeClass.huge
    : bytes > DocumentLimits.largeBytes
    ? SizeClass.large
    : SizeClass.normal;

enum ReadOnlyReason {
  binary,
  undecodable,

  /// [DocumentLimits.hugeLine] 보다 긴 줄이 있다.
  lineTooLong,

  /// [SizeClass.huge]. M4 의 대용량 보기 전까지는 알린 뒤 읽기 전용 편집기로 연다.
  tooLarge,

  /// 파일에 쓸 권한이 없다 (F-08). 풀어서 고칠 수 있지만 저장은 다른 이름으로 해야 한다.
  noPermission,

  /// 사용자가 직접 잠갔다 (F-08).
  locked,

  /// 그림 파일 (W-02)·비교 탭 (W-07): 글이 없고 뷰어로만 본다.
  image;

  /// 사용자가 풀 수 있는 이유인지. 나머지(바이너리·해석 실패·긴 줄·큰 파일)는 고치면 원래 바이트를 되살릴 수 없거나 편집기가 버티지 못한다.
  bool get canUnlock => this == noPermission || this == locked;
}

class LoadedDocument {
  const LoadedDocument({
    required this.path,
    required this.decoded,
    required this.byteLength,
    required this.modified,
    this.writable = true,
  });

  final String path;
  final DecodedText decoded;

  /// 열 때 쓸 수 있었는지 (F-08).
  final bool writable;
  final int byteLength;

  /// 외부 변경 감지(F-06)의 기준.
  final DateTime modified;

  String get text => decoded.text;
  TextFormat get format => decoded.format;
  SizeClass get sizeClass => sizeClassOf(byteLength);

  /// 긴 줄 보호를 걸어야 하는지.
  bool get hasLongLines => decoded.lines.longestLine > DocumentLimits.longLine;

  ReadOnlyReason? get readOnly {
    switch (decoded.problem) {
      case DecodeProblem.binary:
        return ReadOnlyReason.binary;
      case DecodeProblem.undecodable:
        return ReadOnlyReason.undecodable;
      case null:
        break;
    }
    if (sizeClass == SizeClass.huge) return ReadOnlyReason.tooLarge;
    if (decoded.lines.longestLine > DocumentLimits.hugeLine) return ReadOnlyReason.lineTooLong;
    if (!writable) return ReadOnlyReason.noPermission;
    return null;
  }
}

/// [path] 를 읽는다. [encoding] 을 주면 그 인코딩으로 다시 연다 (C-04). 읽기 실패는 [FileSystemException].
Future<LoadedDocument> readDocument(
  String path, {
  TextEncoding? encoding,
  LineEnding defaultLineEnding = LineEnding.lf,
}) async {
  final file = File(path);
  final stat = await file.stat();
  if (stat.type == FileSystemEntityType.notFound) {
    throw PathNotFoundException(path, const OSError('No such file or directory', 2));
  }
  final DecodedText decoded;
  if (stat.size > DocumentLimits.isolateBytes) {
    // 파일을 그 isolate 에서 읽어 바이트를 복사하지 않는다. 결과 글은 Isolate.exit 로 복사 없이 넘어온다.
    decoded = await Isolate.run(
      () => decodeText(File(path).readAsBytesSync(), encoding: encoding, defaultLineEnding: defaultLineEnding),
    );
  } else {
    decoded = decodeText(await file.readAsBytes(), encoding: encoding, defaultLineEnding: defaultLineEnding);
  }
  return LoadedDocument(
    path: path,
    decoded: decoded,
    byteLength: stat.size,
    modified: stat.modified,
    writable: await _canWrite(file),
  );
}

/// 쓰기로 열 수 있는지 본다 — 이어 쓰기로 열었다 닫기만 하고 아무것도 쓰지 않는다 (파일도 수정 시각도 그대로).
/// 권한이 없거나, Windows 의 읽기 전용 속성이거나, 다른 프로그램이 잠갔으면 false (어느 쪽이든 저장이 안 된다).
Future<bool> _canWrite(File file) async {
  try {
    final raf = await file.open(mode: FileMode.append);
    await raf.close();
    return true;
  } on FileSystemException {
    return false;
  }
}

/// 권한 때문에 실패했는지 (EPERM, EACCES, EROFS, Windows 의 ERROR_ACCESS_DENIED).
bool isPermissionDenied(Object error) {
  final code = error is FileSystemException ? error.osError?.errorCode : null;
  if (code == null) return false;
  return Platform.isWindows ? code == 5 : (code == 1 || code == 13 || code == 30);
}

sealed class SaveResult {
  const SaveResult();
}

class Saved extends SaveResult {
  const Saved({required this.path, required this.byteLength, required this.modified});

  /// 실제로 쓴 파일 (심볼릭 링크를 따라간 것).
  final String path;
  final int byteLength;
  final DateTime modified;
}

/// [format] 으로 표현할 수 없는 글자가 있어 저장하지 않았다. 파일은 그대로다.
class Unencodable extends SaveResult {
  const Unencodable({required this.offset, required this.line, required this.column, required this.character});

  final int offset;

  /// 0부터 센다.
  final int line;
  final int column;
  final String character;
}

/// LF 로 정리된 [text] 를 [format] 으로 [path] 에 저장한다. I/O 실패는 [SaveException].
Future<SaveResult> saveDocument(String path, String text, TextFormat format, SaveCopies copies) async {
  final encoded = text.length > DocumentLimits.isolateBytes
      ? await Isolate.run(() => _encode(text, format))
      : _encode(text, format);
  final bytes = encoded.bytes;
  if (bytes == null) {
    final at = encoded.failedAt;
    final pos = lineColumnAt(text, at);
    return Unencodable(offset: at, line: pos.line, column: pos.column, character: _charAt(text, at));
  }
  final written = await writeFileSafely(path, bytes, copies);
  final stat = await File(written).stat();
  return Saved(path: written, byteLength: bytes.length, modified: stat.modified);
}

({Uint8List? bytes, int failedAt}) _encode(String text, TextFormat format) {
  final r = encodeText(text, format);
  return (bytes: r.bytes, failedAt: r.failedAt);
}

String _charAt(String text, int i) {
  final unit = text.codeUnitAt(i);
  if (unit >= 0xD800 && unit <= 0xDBFF && i + 1 < text.length) return text.substring(i, i + 2);
  return text[i];
}
