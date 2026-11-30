import 'dart:typed_data';

import 'package:daylight_notebook/core/document/image_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Uint8List b(List<int> bytes) => Uint8List.fromList(bytes);

  test('images are known by their first bytes, not the name', () {
    expect(ImageKind.sniff(b([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0])), ImageKind.png);
    expect(ImageKind.sniff(b([0xFF, 0xD8, 0xFF, 0xE0])), ImageKind.jpeg);
    expect(ImageKind.sniff(b('GIF89a......'.codeUnits)), ImageKind.gif);
    expect(ImageKind.sniff(b('RIFF\x00\x00\x00\x00WEBP'.codeUnits)), ImageKind.webp);
    expect(ImageKind.sniff(b('BM\x00\x00\x00\x00'.codeUnits)), ImageKind.bmp);
  });

  test('text, a RIFF that is not WebP, and short files are not images', () {
    expect(ImageKind.sniff(b('hello world!'.codeUnits)), isNull);
    expect(ImageKind.sniff(b('RIFF\x00\x00\x00\x00WAVE'.codeUnits)), isNull);
    expect(ImageKind.sniff(b('BM'.codeUnits)), isNull);
    expect(ImageKind.sniff(b([])), isNull);
  });
}
