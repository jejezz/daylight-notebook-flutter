// 두 글의 줄 비교 (FEATURES.md W-07). Flutter 에 의존하지 않는다.
// Myers 의 O((N+M)·D) 방법. 앞뒤의 같은 줄은 먼저 떼어 내고, 줄은 정수로 바꿔 비교한다. 다른 곳이 아주 많으면
// ([maxEdits] 초과) 끝까지 찾지 않고 남은 부분을 통째로 "바뀜"으로 둔다 — 결과는 맞지만 가장 짧지 않을 수 있다.
// 되짚기 기록은 단계 d 마다 닿을 수 있는 대각선 2d+1 칸만 Int32 로 남긴다 (3000 단계면 약 36 MB).
// 결과는 나란히 보일 줄 쌍들([DiffRow])과, 붙어 있는 다른 줄 묶음([DiffBlock]) — 다음·이전 차이로 오간다.

import 'dart:typed_data';

enum DiffKind { same, removed, added, changed }

/// 나란히 보일 한 줄: 왼쪽·오른쪽의 줄 번호(0부터, 없으면 null).
class DiffRow {
  const DiffRow(this.kind, this.left, this.right);

  final DiffKind kind;
  final int? left;
  final int? right;

  @override
  String toString() => '$kind($left,$right)';
}

/// 붙어 있는 다른 줄들: [DiffResult.rows] 의 [start]부터 [end] 앞까지.
class DiffBlock {
  const DiffBlock(this.start, this.end);
  final int start;
  final int end;
}

class DiffResult {
  const DiffResult(this.rows, this.blocks, {this.truncated = false});

  final List<DiffRow> rows;
  final List<DiffBlock> blocks;

  /// 다른 곳이 너무 많아 가장 짧은 답을 끝까지 찾지 않았다.
  final bool truncated;

  int get added => rows.where((r) => r.right != null && r.kind != DiffKind.same).length;
  int get removed => rows.where((r) => r.left != null && r.kind != DiffKind.same).length;
}

/// [left]·[right] 의 줄을 비교한다. [ignoreWhitespace] 면 줄 안의 공백 차이(앞뒤 공백, 공백 개수)를 같은 것으로 본다.
DiffResult diffLines(List<String> left, List<String> right, {bool ignoreWhitespace = false, int maxEdits = 3000}) {
  final ids = <String, int>{};
  String key(String line) => ignoreWhitespace ? line.trim().replaceAll(RegExp(r'\s+'), ' ') : line;
  final a = [for (final l in left) ids.putIfAbsent(key(l), () => ids.length)];
  final b = [for (final l in right) ids.putIfAbsent(key(l), () => ids.length)];

  // 앞뒤의 같은 줄.
  var head = 0;
  while (head < a.length && head < b.length && a[head] == b[head]) {
    head++;
  }
  var tail = 0;
  while (tail < a.length - head && tail < b.length - head && a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
    tail++;
  }
  final ops = <_Op>[];
  for (var i = 0; i < head; i++) {
    ops.add(_Op.same);
  }
  final midA = a.sublist(head, a.length - tail), midB = b.sublist(head, b.length - tail);
  final truncated = !_myers(midA, midB, ops, maxEdits);
  for (var i = 0; i < tail; i++) {
    ops.add(_Op.same);
  }
  return _rows(ops, truncated);
}

enum _Op { same, delete, insert }

/// 가장 짧은 편집을 [out] 에 붙인다. [maxEdits] 를 넘으면 지우기·넣기 통째로 두고 false.
bool _myers(List<int> a, List<int> b, List<_Op> out, int maxEdits) {
  final n = a.length, m = b.length;
  if (n == 0 || m == 0) {
    out.addAll(List.filled(n, _Op.delete));
    out.addAll(List.filled(m, _Op.insert));
    return true;
  }
  final max = n + m;
  final offset = max;
  final v = Int32List(2 * max + 2);
  // trace[d][k + d] = 단계 d 를 시작할 때의 v[k] (k = -d..d).
  final trace = <Int32List>[];
  var found = -1;
  for (var d = 0; d <= max && d <= maxEdits; d++) {
    trace.add(Int32List.sublistView(v, offset - d, offset + d + 1).sublist(0));
    for (var k = -d; k <= d; k += 2) {
      int x;
      if (k == -d || (k != d && v[offset + k - 1] < v[offset + k + 1])) {
        x = v[offset + k + 1];
      } else {
        x = v[offset + k - 1] + 1;
      }
      var y = x - k;
      while (x < n && y < m && a[x] == b[y]) {
        x++;
        y++;
      }
      v[offset + k] = x;
      if (x >= n && y >= m) {
        found = d;
        break;
      }
    }
    if (found >= 0) break;
  }
  if (found < 0) {
    out.addAll(List.filled(n, _Op.delete));
    out.addAll(List.filled(m, _Op.insert));
    return false;
  }
  // 거꾸로 따라가며 편집을 모은다.
  final rev = <_Op>[];
  var x = n, y = m;
  for (var d = found; d > 0; d--) {
    final t = trace[d];
    int at(int k) => t[k + d];
    final k = x - y;
    final prevK = (k == -d || (k != d && at(k - 1) < at(k + 1))) ? k + 1 : k - 1;
    final prevX = at(prevK);
    final prevY = prevX - prevK;
    while (x > prevX && y > prevY) {
      rev.add(_Op.same);
      x--;
      y--;
    }
    if (x == prevX) {
      rev.add(_Op.insert);
      y--;
    } else {
      rev.add(_Op.delete);
      x--;
    }
  }
  while (x > 0 && y > 0) {
    rev.add(_Op.same);
    x--;
    y--;
  }
  out.addAll(rev.reversed);
  return true;
}

/// 편집 목록을 나란히 보일 줄로. 이어진 지우기·넣기는 줄끼리 짝지어 "바뀜", 남는 쪽은 지움·넣음.
DiffResult _rows(List<_Op> ops, bool truncated) {
  final rows = <DiffRow>[];
  final blocks = <DiffBlock>[];
  var l = 0, r = 0, i = 0;
  while (i < ops.length) {
    if (ops[i] == _Op.same) {
      rows.add(DiffRow(DiffKind.same, l++, r++));
      i++;
      continue;
    }
    var dels = 0, ins = 0;
    while (i < ops.length && ops[i] != _Op.same) {
      if (ops[i] == _Op.delete) {
        dels++;
      } else {
        ins++;
      }
      i++;
    }
    final start = rows.length;
    final pairs = dels < ins ? dels : ins;
    for (var k = 0; k < pairs; k++) {
      rows.add(DiffRow(DiffKind.changed, l++, r++));
    }
    for (var k = pairs; k < dels; k++) {
      rows.add(DiffRow(DiffKind.removed, l++, null));
    }
    for (var k = pairs; k < ins; k++) {
      rows.add(DiffRow(DiffKind.added, null, r++));
    }
    blocks.add(DiffBlock(start, rows.length));
  }
  return DiffResult(rows, blocks, truncated: truncated);
}

/// 바뀐 줄 안에서 다른 부분: 같은 앞부분·뒷부분을 뺀 가운데 (왼쪽 [start, leftEnd), 오른쪽 [start, rightEnd)).
({int start, int leftEnd, int rightEnd}) changedSpan(String left, String right) {
  var start = 0;
  while (start < left.length && start < right.length && left.codeUnitAt(start) == right.codeUnitAt(start)) {
    start++;
  }
  var end = 0;
  while (end < left.length - start &&
      end < right.length - start &&
      left.codeUnitAt(left.length - 1 - end) == right.codeUnitAt(right.length - 1 - end)) {
    end++;
  }
  return (start: start, leftEnd: left.length - end, rightEnd: right.length - end);
}
