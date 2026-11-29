// 초대형 글 보기(W-09)의 첫 화면·색인 시간 (PLAN.md §2 의 100 MB·1 GB 항목). 화면 없이 같은 코어를 그대로 쓴다:
// 앞 64 KB 로 인코딩 정하기 → 첫 쪽(256줄) 읽기 = 첫 화면에 필요한 일. 색인은 끝날 때까지 따로 잰다.
//
//   dart run tool/perf/huge_bench.dart <파일>…        (파일이 없으면 만든다: 이름에 100mb·1gb 가 들어가면 그 크기)

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:daylight_notebook/core/document/huge_text.dart';

Future<void> main(List<String> args) async {
  for (final path in args) {
    final file = File(path);
    if (!file.existsSync()) _make(file, path.contains('1gb') ? 1024 : 100);
    final size = file.lengthSync();

    final watch = Stopwatch()..start();
    final raf = await file.open();
    final head = await raf.read(64 * 1024);
    await raf.close();
    final e = detectHugeEncoding(Uint8List.fromList(head));
    final index = LineIndex()..checkpoints[0] = e.bomLength;
    final source = HugeTextSource(path, index: index, encoding: e.encoding, start: e.bomLength);
    final firstPage = Completer<void>();
    source.onLoaded = () => firstPage.isCompleted ? null : firstPage.complete();
    source.line(0);
    final indexing = Completer<void>();
    final indexWatch = Stopwatch()..start();
    final stop = await indexLines(
      path,
      index,
      encoding: e.encoding,
      start: e.bomLength,
      onProgress: () {
        if (index.done && !indexing.isCompleted) indexing.complete();
      },
    );
    await firstPage.future;
    final firstScreen = watch.elapsedMilliseconds;
    await indexing.future;
    final indexed = indexWatch.elapsedMilliseconds;
    stop();
    await source.close();
    final mb = size / 1024 / 1024;
    stdout.writeln(
      '${mb.toStringAsFixed(0)} MB, ${index.lines} lines: first screen $firstScreen ms, '
      'full index $indexed ms (${(mb / indexed * 1000).toStringAsFixed(0)} MB/s), '
      'index memory ~${(index.checkpoints.length * 8 / 1024).toStringAsFixed(0)} KB',
    );
  }
}

void _make(File file, int megabytes) {
  final sink = file.openSync(mode: FileMode.write);
  final line = StringBuffer();
  var written = 0;
  var i = 0;
  while (written < megabytes * 1024 * 1024) {
    line.write('2026-11-29 12:00:00.000 INFO [worker-${i % 16}] request ${i.toString().padLeft(9, '0')} 처리 완료 ok\n');
    i++;
    if (line.length > 1 << 20) {
      final s = line.toString();
      sink.writeStringSync(s);
      written += s.length + s.codeUnits.where((c) => c > 0x7F).length * 2;
      line.clear();
    }
  }
  sink.closeSync();
}
