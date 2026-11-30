// Hex 보기의 파일 읽기 (FEATURES.md W-04). 1 GB 파일에서도 동작해야 하므로 파일 전체를 읽지 않는다:
// 64 KB 쪽(page)을 보일 때 읽고, 최근 64쪽(4 MB)만 기억한다. 읽기는 한 번에 하나씩 차례로 한다 (RandomAccessFile).
// 바이트 찾기는 다른 isolate 에서 4 MB 씩 읽으며 한다 (findBytes).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

class HexSource {
  HexSource(this.path, {this.pageSize = 64 * 1024, this.maxPages = 64});

  final String path;
  final int pageSize;
  final int maxPages;

  /// 쪽을 새로 읽었다 (화면이 다시 그린다).
  void Function()? onLoaded;

  final _pages = <int, Uint8List>{}; // 넣은 차례 = 최근에 쓴 차례 (LinkedHashMap)
  final _loading = <int>{};
  RandomAccessFile? _file;
  Future<void> _queue = Future.value();
  bool _closed = false;

  /// [offset] 의 바이트. 아직 읽지 않았으면 null (읽기를 시작하고 다 읽으면 [onLoaded]).
  int? byteAt(int offset) {
    final page = _page(offset ~/ pageSize);
    if (page == null) return null;
    final i = offset % pageSize;
    return i < page.length ? page[i] : null;
  }

  Uint8List? _page(int index) {
    final hit = _pages.remove(index);
    if (hit != null) {
      _pages[index] = hit;
      return hit;
    }
    _request(index);
    return null;
  }

  void _request(int index) {
    if (_closed || !_loading.add(index)) return;
    _queue = _queue.then((_) async {
      if (_closed) return;
      try {
        final file = _file ??= await File(path).open();
        await file.setPosition(index * pageSize);
        final data = await file.read(pageSize);
        if (_closed) return;
        _pages[index] = data;
        while (_pages.length > maxPages) {
          _pages.remove(_pages.keys.first);
        }
        onLoaded?.call();
      } on FileSystemException {
        // 그새 지워졌거나 잠겼다: 빈칸으로 둔다 (디스크 변경 알림이 따로 온다).
      } finally {
        _loading.remove(index);
      }
    });
  }

  /// 디스크의 파일이 바뀌었다: 기억한 쪽을 버린다.
  void invalidate() {
    _pages.clear();
    onLoaded?.call();
  }

  Future<void> close() async {
    _closed = true;
    _pages.clear();
    await _queue;
    await _file?.close();
    _file = null;
  }
}

/// [pattern] 을 [from] 부터 끝까지, 없으면 처음부터 [from] 까지 찾는다 (돌아서 찾기). 없으면 -1.
/// 다른 isolate 에서 돈다 — 1 GB 를 읽는 동안 화면이 멈추지 않는다.
Future<int> findBytes(String path, Uint8List pattern, int from) =>
    Isolate.run(() => findBytesSync(path, pattern, from));

int findBytesSync(String path, Uint8List pattern, int from, {int chunk = 4 * 1024 * 1024}) {
  if (pattern.isEmpty) return -1;
  final file = File(path).openSync();
  try {
    final length = file.lengthSync();
    int scan(int start, int end) {
      // [start, end) 안에서 시작하는 일치. 쪽 경계에 걸친 일치를 위해 pattern 길이 - 1 만큼 겹쳐 읽는다.
      var pos = start;
      while (pos < end) {
        file.setPositionSync(pos);
        final want = (end - pos) + pattern.length - 1;
        final buf = file.readSync(want < chunk ? want : chunk);
        final last = buf.length - pattern.length;
        final first = pattern[0];
        for (var i = 0; i <= last && pos + i < end; i++) {
          if (buf[i] != first) continue;
          var j = 1;
          while (j < pattern.length && buf[i + j] == pattern[j]) {
            j++;
          }
          if (j == pattern.length) return pos + i;
        }
        if (buf.length < pattern.length) break;
        pos += buf.length - pattern.length + 1;
      }
      return -1;
    }

    final start = from.clamp(0, length);
    final ahead = scan(start, length);
    return ahead >= 0 ? ahead : scan(0, start);
  } finally {
    file.closeSync();
  }
}

/// 찾을 것을 바이트로. [hex] 면 `4D 5A`·`4d5a` 처럼 두 자리씩 (공백 무시), 아니면 UTF-8 글. 틀린 hex 는 null.
Uint8List? parsePattern(String input, {required bool hex}) {
  if (!hex) return input.isEmpty ? null : Uint8List.fromList(utf8.encode(input));
  final digits = input.replaceAll(RegExp(r'\s'), '');
  if (digits.isEmpty || digits.length.isOdd || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(digits)) return null;
  return Uint8List.fromList([
    for (var i = 0; i < digits.length; i += 2) int.parse(digits.substring(i, i + 2), radix: 16),
  ]);
}

/// 오프셋 입력: `0x1F40`·`1f40h`·`1F40`(a–f 가 있으면) 은 16진수, 숫자만이면 10진수. 틀리면 null.
int? parseOffset(String input) {
  final t = input.trim().toLowerCase().replaceAll('_', '');
  if (t.isEmpty) return null;
  if (t.startsWith('0x')) return int.tryParse(t.substring(2), radix: 16);
  if (t.endsWith('h')) return int.tryParse(t.substring(0, t.length - 1), radix: 16);
  if (RegExp(r'[a-f]').hasMatch(t)) return int.tryParse(t, radix: 16);
  return int.tryParse(t);
}
