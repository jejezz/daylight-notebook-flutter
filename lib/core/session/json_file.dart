// 앱 데이터 폴더의 작은 JSON 파일 읽기·쓰기. 임시 파일에 쓴 뒤 바꿔쳐서, 쓰다 꺼져도 이전 내용이 남는다.
// 이 폴더는 앱 것이라 권한·링크를 지킬 필요가 없다 (사용자 파일은 safe_write.dart).

import 'dart:convert';
import 'dart:io';

/// 없거나 깨졌으면 null.
Future<Object?> readJsonFile(File file) async {
  try {
    return jsonDecode(await file.readAsString());
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
}

Future<void> writeJsonFile(File file, Object? value) async {
  await file.parent.create(recursive: true);
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsString(jsonEncode(value), flush: true);
  await tmp.rename(file.path);
}

/// 쓰기를 한 줄로 세운다. 나중 쓰기가 먼저 끝나 오래된 내용이 남는 일을 막는다.
class SerialWriter {
  Future<void> _last = Future.value();

  Future<void> run(Future<void> Function() job) {
    final next = _last.then((_) => job());
    _last = next.catchError((Object _) {});
    return next;
  }
}
