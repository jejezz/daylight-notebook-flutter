// 초대형 파일 스트리밍 찾기 (FEATURES.md Q-07). 다른 isolate 에서 4 MB 씩 읽어 줄 단위로 찾고, 찾은 것을 모아
// 조금씩(0.1초마다) 보낸다 — 화면은 처음 찾은 것부터 바로 오갈 수 있다. 규칙은 폴더에서 찾기와 같은 [SearchQuery]
// (대소문자·정규식·단어 단위, 한글 \w). 일치는 한 줄 안에서만 (줄을 넘는 정규식 일치는 세지 않는다).
// 쪽 경계에 걸린 줄은 다음 쪽으로 넘겨 함께 읽는다. 일치가 [maxHits] 를 넘으면 멈추고 알린다.

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../document/huge_text.dart';
import '../document/text_codec.dart';
import '../document/text_format.dart';
import 'search_query.dart';

class HugeHit {
  const HugeHit(this.line, this.column, this.length);

  /// 0부터.
  final int line;
  final int column;
  final int length;

  @override
  bool operator ==(Object other) =>
      other is HugeHit && other.line == line && other.column == column && other.length == length;

  @override
  int get hashCode => Object.hash(line, column, length);

  @override
  String toString() => 'HugeHit($line:$column+$length)';
}

/// 찾기 진행. [hits] 는 지난번 뒤로 새로 찾은 것만.
typedef HugeSearchProgress = ({List<HugeHit> hits, int scannedBytes, bool done, bool truncated});

typedef _Job = ({
  SendPort send,
  String path,
  int start,
  int startLine,
  String encoding,
  Map<String, Object> query,
  int maxHits,
});

/// [path] 에서 [query] 를 찾기 시작한다. [start] 바이트가 [startLine] 번째 줄의 시작이다 (늘어난 끝만 찾을 때).
/// [onProgress] 는 화면 쪽에서 불린다. 돌려준 함수를 부르면 멈춘다.
Future<void Function()> searchHugeFile(
  String path, {
  required TextEncoding encoding,
  int start = 0,
  int startLine = 0,
  required SearchQuery query,
  int maxHits = 100000,
  required void Function(HugeSearchProgress progress) onProgress,
}) async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn<_Job>(_search, (
    send: port.sendPort,
    path: path,
    start: start,
    startLine: startLine,
    encoding: encoding.name,
    query: query.toJson(),
    maxHits: maxHits,
  ), errorsAreFatal: false);
  port.listen((message) {
    final m = message as ({List<int> hits, int scanned, bool done, bool truncated});
    final hits = [for (var i = 0; i + 2 < m.hits.length; i += 3) HugeHit(m.hits[i], m.hits[i + 1], m.hits[i + 2])];
    onProgress((hits: hits, scannedBytes: m.scanned, done: m.done, truncated: m.truncated));
    if (m.done) port.close();
  });
  return () {
    isolate.kill(priority: Isolate.beforeNextEvent);
    port.close();
  };
}

Future<void> _search(_Job job) async {
  final encoding = TextEncoding.values.byName(job.encoding);
  final re = SearchQuery.fromJson(job.query).compile();
  final shape = newlineShape(encoding);
  var pending = <int>[]; // line, column, length 셋씩 (보내기 가볍게)
  var total = 0;
  var lastSent = DateTime.now();
  var truncated = false;
  var lineBase = job.startLine;
  var scanned = 0;
  void flush({required bool done}) {
    job.send.send((hits: pending, scanned: scanned, done: done, truncated: truncated));
    pending = <int>[];
    lastSent = DateTime.now();
  }

  try {
    var position = job.start;
    var carry = Uint8List(0);
    const chunk = 4 * 1024 * 1024;
    while (!truncated) {
      await yieldToKill();
      final read = readChunkSync(job.path, position, chunk);
      position += read.length;
      final eof = read.isEmpty;
      scanned += read.length;
      // 이어 붙인 바이트에서 마지막 줄바꿈까지가 이번에 찾을 곳, 나머지는 다음으로.
      final bytes = carry.isEmpty
          ? read
          : (BytesBuilder(copy: false)
                  ..add(carry)
                  ..add(read))
                .takeBytes();
      var cut = bytes.length;
      if (!eof) {
        cut = _afterLastNewline(bytes, shape.unit, shape.bigEndian);
        if (cut <= 0) {
          carry = bytes; // 4 MB 넘게 줄바꿈이 없다: 더 읽는다
          continue;
        }
      }
      final text = decodeText(Uint8List.sublistView(bytes, 0, cut), encoding: encoding).text;
      carry = eof ? Uint8List(0) : Uint8List.fromList(Uint8List.sublistView(bytes, cut));
      // 줄 시작 위치들 (이번 글 안).
      final starts = <int>[0];
      for (var i = text.indexOf('\n'); i >= 0; i = text.indexOf('\n', i + 1)) {
        starts.add(i + 1);
      }
      for (final m in re.allMatches(text)) {
        if (m.end == m.start) continue;
        // m.start 가 든 줄 (이분 찾기).
        var lo = 0, hi = starts.length - 1;
        while (lo < hi) {
          final mid = (lo + hi + 1) >> 1;
          if (starts[mid] <= m.start) {
            lo = mid;
          } else {
            hi = mid - 1;
          }
        }
        final lineEnd = lo + 1 < starts.length ? starts[lo + 1] - 1 : text.length;
        if (m.end > lineEnd) continue; // 줄을 넘는 일치
        pending
          ..add(lineBase + lo)
          ..add(m.start - starts[lo])
          ..add(m.end - m.start);
        if (++total >= job.maxHits) {
          truncated = true;
          break;
        }
      }
      // 이번 글이 줄바꿈으로 끝나면 마지막 빈 "줄"은 다음 쪽의 첫 줄이다.
      lineBase += text.endsWith('\n') ? starts.length - 1 : starts.length;
      if (DateTime.now().difference(lastSent) > const Duration(milliseconds: 100)) flush(done: false);
      if (eof) break;
    }
  } on FileSystemException {
    // 그새 지워졌거나 읽을 수 없게 됐다: 찾은 데까지로 끝낸다.
  }
  flush(done: true);
}

/// [bytes] 의 마지막 줄바꿈 바로 뒤 자리. 없으면 0.
int _afterLastNewline(Uint8List bytes, int unit, bool bigEndian) {
  if (unit == 1) return bytes.lastIndexOf(0x0A) + 1;
  final lo = bigEndian ? 1 : 0;
  for (var i = (bytes.length & ~1) - 2; i >= 0; i -= 2) {
    if (bytes[i + lo] == 0x0A && bytes[i + 1 - lo] == 0) return i + 2;
  }
  return 0;
}
