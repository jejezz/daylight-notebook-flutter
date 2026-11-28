// 저장하다 실패해도 원본을 잃지 않는 쓰기 (PLAN.md §4.4, FEATURES.md F-03).
//
// 방식: 이미 있는 파일은 **원본을 앱 폴더에 복사해 둔 뒤 제자리에 쓴다.** 쓰기가 실패하면 복사본으로 되돌리고,
// 앱이 쓰는 도중에 꺼지면 다음 실행 때 [SaveCopies.pending] 으로 복사본을 찾는다.
// 임시 파일에 쓰고 바꿔치는 방식을 쓰지 않는 이유 (PLAN.md §8 결정 13): Dart 에는 권한(chmod)·소유자·
// 하드 링크 수를 다루는 API 가 없어, 바꿔치면 실행 권한·하드 링크·Windows 파일 속성·ACL 이 조용히 바뀐다.
// 제자리 쓰기는 이것들을 모두 그대로 둔다. 심볼릭 링크는 링크가 가리키는 파일에 쓴다.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

enum SaveFailure {
  /// 쓸 권한이 없거나, 읽기 전용 속성이거나, 다른 프로그램이 잠갔다. 원본은 그대로다.
  notWritable,

  /// 저장 전 복사본을 만들지 못했다 (디스크 공간 등). 원본은 그대로다.
  copyFailed,

  /// 쓰다가 실패했고 원본으로 되돌렸다.
  writeFailed,

  /// 쓰다가 실패했고 되돌리지도 못했다. 원본은 [SaveException.keptCopy] 에 있다.
  restoreFailed,
}

class SaveException implements Exception {
  const SaveException(this.failure, this.path, this.cause, {this.keptCopy});

  final SaveFailure failure;
  final String path;
  final Object cause;
  final String? keptCopy;

  @override
  String toString() => 'SaveException(${failure.name}, $path, $cause${keptCopy == null ? '' : ', copy: $keptCopy'})';
}

/// 앱이 쓰다 꺼진 저장의 원본 복사본.
class PendingSaveCopy {
  const PendingSaveCopy(this.originalPath, this.copyPath, this.startedAt);

  final String originalPath;
  final String copyPath;
  final DateTime startedAt;
}

/// 저장 전 복사본을 두는 폴더 (앱 데이터 폴더 아래). 사용자 폴더를 어지럽히지 않고, 폴더에 쓸 권한이 없어도 된다.
class SaveCopies {
  SaveCopies(this.dir);

  final Directory dir;
  final _random = Random();

  /// 지난 실행에서 끝나지 않은 저장들. 시작할 때 사용자에게 알린다.
  Future<List<PendingSaveCopy>> pending() async {
    if (!await dir.exists()) return const [];
    final out = <PendingSaveCopy>[];
    await for (final entry in dir.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
        final copy = entry.path.substring(0, entry.path.length - 5);
        if (!await File(copy).exists()) continue;
        out.add(PendingSaveCopy(json['path'] as String, copy, DateTime.parse(json['startedAt'] as String)));
      } on Object {
        // 깨진 기록은 건너뛴다. 복사본 자체는 지우지 않는다.
      }
    }
    return out;
  }

  /// 사용자가 확인한 복사본을 지운다.
  Future<void> discard(PendingSaveCopy copy) async {
    await _deleteQuietly(copy.copyPath);
    await _deleteQuietly('${copy.copyPath}.json');
  }

  Future<String> _begin(String target) async {
    await dir.create(recursive: true);
    final stamp = DateTime.now();
    final name = '${stamp.microsecondsSinceEpoch}-${_random.nextInt(1 << 32).toRadixString(16)}';
    final copy = '${dir.path}${Platform.pathSeparator}$name';
    await File(target).copy(copy);
    await File('$copy.json').writeAsString(jsonEncode({'path': target, 'startedAt': stamp.toIso8601String()}), flush: true);
    return copy;
  }

  Future<void> _end(String copy) async {
    await _deleteQuietly('$copy.json');
    await _deleteQuietly(copy);
  }
}

Future<void> _deleteQuietly(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    // 이미 없다.
  }
}

/// [bytes] 를 [path] 에 쓴다. 실패하면 [SaveException]. 반환값은 실제로 쓴 파일 경로(링크를 따라간 것).
Future<String> writeFileSafely(String path, Uint8List bytes, SaveCopies copies) async {
  var target = path;
  if (await FileSystemEntity.isLink(path)) {
    try {
      target = await File(path).resolveSymbolicLinks();
    } on FileSystemException catch (e) {
      // 가리키는 파일이 없는 링크. 링크를 파일로 바꿔 버리지 않는다.
      throw SaveException(SaveFailure.notWritable, path, e);
    }
  }

  final file = File(target);
  if (!await file.exists()) {
    try {
      await file.writeAsBytes(bytes, flush: true);
      return target;
    } on FileSystemException catch (e) {
      await _deleteQuietly(target);
      throw SaveException(SaveFailure.notWritable, target, e);
    }
  }

  // 자르지 않고 열어 쓸 수 있는지 먼저 본다 (append 는 파일을 자르지 않는다).
  try {
    await (await file.open(mode: FileMode.append)).close();
  } on FileSystemException catch (e) {
    throw SaveException(SaveFailure.notWritable, target, e);
  }

  final String copy;
  try {
    copy = await copies._begin(target);
  } on FileSystemException catch (e) {
    throw SaveException(SaveFailure.copyFailed, target, e);
  }

  try {
    await file.writeAsBytes(bytes, flush: true);
  } on FileSystemException catch (e) {
    try {
      // 제자리 쓰기로 되돌린다 — File.copy 로 덮으면 파일 속성이 바뀔 수 있다.
      await file.writeAsBytes(await File(copy).readAsBytes(), flush: true);
    } on FileSystemException {
      throw SaveException(SaveFailure.restoreFailed, target, e, keptCopy: copy);
    }
    await copies._end(copy);
    throw SaveException(SaveFailure.writeFailed, target, e);
  }
  await copies._end(copy);
  return target;
}
