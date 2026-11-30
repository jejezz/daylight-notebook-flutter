import 'dart:io';

/// 시험의 임시 폴더를 지운다. Windows 는 열린 파일이 있으면 지우지 못하는데, 시험이 끝난 직후에는 죽인 검색·색인
/// isolate 나 마무리 중인 쓰기가 파일을 잠깐 더 쥐고 있을 수 있다. 5초까지 다시 해 보고, 그래도 안 되면 실패다
/// (닫지 않는 파일이 있다).
Future<void> deleteTempDir(Directory dir) async {
  for (var attempt = 0; ; attempt++) {
    try {
      dir.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      if (attempt >= 100) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}
