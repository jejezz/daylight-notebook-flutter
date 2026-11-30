// 그림 파일 알아보기 (FEATURES.md W-02). 확장자가 아니라 앞 바이트로 본다 — 이름이 틀려도 그림이면 그림으로,
// `.png` 라도 그림이 아니면 글로 연다. SVG 는 글(XML)이라 여기서 다루지 않는다 (viewers/svg_view.dart).

import 'dart:io';
import 'dart:typed_data';

enum ImageKind {
  png('PNG'),
  jpeg('JPEG'),
  gif('GIF'),
  webp('WebP'),
  bmp('BMP');

  const ImageKind(this.label);

  /// 보이는 이름 (번역하지 않는다).
  final String label;

  static const headLength = 12;

  /// 앞 [headLength] 바이트로 알아본다. 그림이 아니면 null.
  static ImageKind? sniff(Uint8List head) {
    bool at(int offset, List<int> bytes) {
      if (head.length < offset + bytes.length) return false;
      for (var i = 0; i < bytes.length; i++) {
        if (head[offset + i] != bytes[i]) return false;
      }
      return true;
    }

    if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return png;
    if (at(0, const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (at(0, 'GIF87a'.codeUnits) || at(0, 'GIF89a'.codeUnits)) return gif;
    if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) return webp;
    if (at(0, 'BM'.codeUnits) && head.length >= 6) return bmp;
    return null;
  }

  /// [path] 의 앞부분을 읽어 알아본다. 읽지 못하면 null (글로 열어 보고 그쪽에서 알린다).
  static Future<ImageKind?> sniffFile(String path) async {
    RandomAccessFile? file;
    try {
      file = await File(path).open();
      return sniff(await file.read(headLength));
    } on FileSystemException {
      return null;
    } finally {
      await file?.close();
    }
  }
}
