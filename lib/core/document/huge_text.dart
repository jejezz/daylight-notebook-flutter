// 초대형 글 보기 (FEATURES.md W-09, PLAN.md §4.3): 50 MB 넘는 글 파일을 편집기 없이 읽기 전용으로.
// 파일 전체를 읽지 않는다:
// - 줄 색인: 다른 isolate 에서 4 MB 씩 읽으며 줄바꿈을 세고, 32줄마다 그 줄의 시작 위치만 남긴다 (1천만 줄이면 약 2.5 MB).
//   색인하는 동안에도 진행을 보내 화면이 늘어난 줄까지 보인다.
// - 줄 읽기: 256줄씩(쪽) 그 쪽의 첫 색인 위치부터 읽어 풀고, 최근 32쪽만 기억한다. 첫 쪽은 색인을 기다리지 않는다 (위치 0).
// - 아주 긴 줄은 앞 [maxLineChars] 자만 보인다. 한 쪽을 읽는 데 [maxPageBytes] 를 넘으면 거기서 멈추고 나머지 줄은 비워 둔다.
// 줄바꿈 바이트(0x0A)가 다른 글자 안에 나오지 않는 인코딩(UTF-8·CP949·코드 페이지들)은 1바이트씩, UTF-16 은 2바이트씩 본다.

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'text_codec.dart';
import 'text_format.dart';

/// 줄 시작 색인. [every] 줄마다 그 줄의 바이트 위치.
class LineIndex {
  LineIndex({this.every = 32});

  final int every;

  /// checkpoints[i] = (i × every) 번째 줄의 시작 (0부터).
  final List<int> checkpoints = [0];

  /// 지금까지 센 줄 (끝났으면 파일의 줄 수).
  int lines = 1;
  int indexedBytes = 0;

  /// 색인이 닿은 파일 위치 (다음에 이어서 색인할 곳, W-08).
  int endOffset = 0;
  bool done = false;

  /// [line] 이 든 쪽을 읽을 수 있는지 (그 색인 위치가 있는지).
  int? checkpointFor(int line) {
    final i = line ~/ every;
    return i < checkpoints.length ? checkpoints[i] : null;
  }
}

/// 인코딩의 줄바꿈 모양: 한 글자 단위(1·2바이트)와 UTF-16 바이트 순서.
({int unit, bool bigEndian}) newlineShape(TextEncoding e) => switch (e) {
  TextEncoding.utf16le => (unit: 2, bigEndian: false),
  TextEncoding.utf16be => (unit: 2, bigEndian: true),
  _ => (unit: 1, bigEndian: false),
};

typedef _IndexMessage = ({List<int> checkpoints, int lines, int bytes, int end, bool done});

/// [position] 부터 [count] 바이트까지 읽고 파일을 바로 닫는다 (색인·찾기 isolate 용).
///
/// 그 isolate 들은 도중에 멈춘다(`kill`). 파일을 쥔 채 죽으면 Windows 에서는 앱이 끝날 때까지 잠겨 지우거나 이름을
/// 바꿀 수 없다. 그래서 파일은 한 번 읽는 동안에만 열고, 일은 `beforeNextEvent` 로 읽기 사이([yieldToKill])에서만 멈춘다.
Uint8List readChunkSync(String path, int position, int count) {
  final file = File(path).openSync();
  try {
    file.setPositionSync(position);
    return file.readSync(count);
  } finally {
    file.closeSync();
  }
}

/// 이벤트 루프에 한 번 돌아간다: 멈추라는 요청이 와 있으면 isolate 가 여기서 끝난다.
Future<void> yieldToKill() => Future<void>.delayed(Duration.zero);

/// [path] 의 줄을 다른 isolate 에서 색인한다. [onProgress] 는 화면 쪽 isolate 에서 불린다. [start] 는 BOM 뒤.
/// [resume] 이면 [index] 가 닿은 곳([LineIndex.endOffset])부터 이어서 센다 — 파일이 늘었을 때 (로그 따라가기, W-08).
/// 돌려준 함수를 부르면 멈춘다.
Future<void Function()> indexLines(
  String path,
  LineIndex index, {
  required TextEncoding encoding,
  int start = 0,
  bool resume = false,
  required void Function() onProgress,
}) async {
  final from = resume ? index.endOffset : start;
  final firstLine = resume ? index.lines : 1;
  final bytesBefore = resume ? index.indexedBytes : 0;
  index.done = false;
  final port = ReceivePort();
  final shape = newlineShape(encoding);
  final every = index.every;
  final isolate = await Isolate.spawn<_IndexJob>(_indexInIsolate, (
    send: port.sendPort,
    path: path,
    start: from,
    firstLine: firstLine,
    unit: shape.unit,
    bigEndian: shape.bigEndian,
    every: every,
  ), errorsAreFatal: false);
  port.listen((message) {
    final m = message as _IndexMessage;
    index.checkpoints.addAll(m.checkpoints);
    index.lines = m.lines;
    index.indexedBytes = bytesBefore + m.bytes;
    index.endOffset = m.end;
    index.done = m.done;
    onProgress();
    if (m.done) port.close();
  });
  return () {
    isolate.kill(priority: Isolate.beforeNextEvent);
    port.close();
  };
}

typedef _IndexJob = ({SendPort send, String path, int start, int firstLine, int unit, bool bigEndian, int every});

/// 색인 isolate 의 일. 받은 값만 쓴다 (화면 쪽의 포트·객체를 잡지 않게 맨 위 함수로).
Future<void> _indexInIsolate(_IndexJob job) async {
  final send = job.send;
  final every = job.every;
  var pos = job.start;
  var lines = job.firstLine;
  var pending = <int>[];
  var lastSent = DateTime.now();
  const chunk = 4 * 1024 * 1024;
  try {
    // 시작할 때의 길이까지만 센다. 그 뒤에 늘어난 끝은 이어서 색인한다.
    final length = File(job.path).lengthSync();
    while (pos < length) {
      await yieldToKill();
      final buf = readChunkSync(job.path, pos, chunk);
      if (buf.isEmpty) break;
      final n = buf.length;
      if (job.unit == 1) {
        for (var i = 0; i < n; i++) {
          if (buf[i] == 0x0A) {
            if (lines % every == 0) pending.add(pos + i + 1);
            lines++;
          }
        }
      } else {
        final lo = job.bigEndian ? 1 : 0;
        for (var i = 0; i + 1 < n; i += 2) {
          if (buf[i + lo] == 0x0A && buf[i + 1 - lo] == 0) {
            if (lines % every == 0) pending.add(pos + i + 2);
            lines++;
          }
        }
      }
      pos += n;
      final now = DateTime.now();
      if (now.difference(lastSent) > const Duration(milliseconds: 100)) {
        send.send((checkpoints: pending, lines: lines, bytes: pos - job.start, end: pos, done: false));
        pending = <int>[];
        lastSent = now;
      }
    }
  } on FileSystemException {
    // 그새 지워졌거나 읽을 수 없게 됐다: 센 데까지로 끝낸다.
  }
  send.send((checkpoints: pending, lines: lines, bytes: pos - job.start, end: pos, done: true));
}

/// 보이는 줄을 쪽 단위로 읽어 기억한다 (hex_source.dart 와 같은 방식).
class HugeTextSource {
  HugeTextSource(
    this.path, {
    required this.index,
    required this.encoding,
    this.start = 0,
    this.pageLines = 256,
    this.maxPages = 32,
    this.maxLineChars = 10000,
    this.maxPageBytes = 8 * 1024 * 1024,
  }) : assert(pageLines % index.every == 0);

  final String path;
  final LineIndex index;
  TextEncoding encoding;

  /// BOM 뒤 첫 바이트.
  final int start;
  final int pageLines;
  final int maxPages;
  final int maxLineChars;
  final int maxPageBytes;

  void Function()? onLoaded;

  final _pages = <int, List<String>>{};
  final _loading = <int>{};
  RandomAccessFile? _file;
  Future<void> _queue = Future.value();
  bool _closed = false;

  /// [line] 의 글. 아직 읽지 않았으면 null (읽기를 시작한다 — 그 쪽의 색인이 아직 없으면 색인이 닿은 뒤에).
  String? line(int line) {
    final p = line ~/ pageLines;
    final page = _pages.remove(p);
    if (page != null) {
      _pages[p] = page;
      final i = line - p * pageLines;
      return i < page.length ? page[i] : '';
    }
    _request(p);
    return null;
  }

  /// [line] 이 든 쪽부터 뒤의 기억을 버린다 (파일 끝이 늘었다: 마지막 줄이 길어졌을 수 있다).
  void invalidateFrom(int line) {
    final first = line ~/ pageLines;
    _pages.removeWhere((p, _) => p >= first);
    onLoaded?.call();
  }

  /// 인코딩을 바꿨다: 다시 읽는다.
  void reset({TextEncoding? encoding}) {
    if (encoding != null) this.encoding = encoding;
    _pages.clear();
    onLoaded?.call();
  }

  void _request(int page) {
    if (_closed || _loading.contains(page)) return;
    final from = page == 0 ? start : index.checkpointFor(page * pageLines);
    if (from == null) return; // 색인이 닿으면 화면이 다시 묻는다
    _loading.add(page);
    _queue = _queue.then((_) async {
      if (_closed) return;
      try {
        final file = _file ??= await File(path).open();
        final lines = await _readPage(file, from);
        if (_closed) return;
        _pages[page] = lines;
        while (_pages.length > maxPages) {
          _pages.remove(_pages.keys.first);
        }
        onLoaded?.call();
      } on FileSystemException {
        // 그새 바뀌었거나 지워졌다: 빈 줄로 둔다.
      } finally {
        _loading.remove(page);
      }
    });
  }

  Future<List<String>> _readPage(RandomAccessFile file, int from) async {
    final shape = newlineShape(encoding);
    await file.setPosition(from);
    final bytes = BytesBuilder(copy: false);
    var newlines = 0;
    var read = 0;
    var cut = -1;
    while (newlines < pageLines && read < maxPageBytes) {
      final buf = await file.read(256 * 1024);
      if (buf.isEmpty) break;
      if (shape.unit == 1) {
        for (var i = 0; i < buf.length; i++) {
          if (buf[i] == 0x0A && ++newlines == pageLines) {
            cut = read + i + 1;
            break;
          }
        }
      } else {
        final lo = shape.bigEndian ? 1 : 0;
        for (var i = 0; i + 1 < buf.length; i += 2) {
          if (buf[i + lo] == 0x0A && buf[i + 1 - lo] == 0 && ++newlines == pageLines) {
            cut = read + i + 2;
            break;
          }
        }
      }
      bytes.add(buf);
      read += buf.length;
    }
    var data = bytes.takeBytes();
    if (cut >= 0) data = Uint8List.sublistView(data, 0, cut);
    if (shape.unit == 2 && data.length.isOdd) data = Uint8List.sublistView(data, 0, data.length - 1);
    final text = decodeText(data, encoding: encoding).text;
    final lines = text.split('\n');
    if (cut >= 0 && lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
    return [for (final l in lines.take(pageLines)) l.length > maxLineChars ? '${l.substring(0, maxLineChars)}…' : l];
  }

  Future<void> close() async {
    _closed = true;
    _pages.clear();
    await _queue;
    await _file?.close();
    _file = null;
  }
}

/// 앞부분 [head] 로 인코딩·BOM 을 정한다 (50 MB 넘는 파일을 다 읽지 않으려고). 줄 가운데에서 자르지 않게 마지막 줄바꿈까지만 본다.
({TextEncoding encoding, int bomLength, bool confident}) detectHugeEncoding(Uint8List head) {
  var end = head.length;
  final nl = head.lastIndexOf(0x0A);
  if (nl > 0 && nl < head.length - 1) end = nl + 1;
  final sample = Uint8List.sublistView(head, 0, end);
  final decoded = decodeText(sample);
  final e = decoded.format.encoding;
  final bom = !decoded.format.bom
      ? 0
      : switch (e) {
          TextEncoding.utf8 => 3,
          TextEncoding.utf16le || TextEncoding.utf16be => 2,
          _ => 0,
        };
  return (encoding: e, bomLength: bom, confident: decoded.confident);
}
