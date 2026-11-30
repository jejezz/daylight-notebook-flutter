// 코드 접기 (FEATURES.md V-02).
//
// - 괄호 언어는 편집기 기본 분석(괄호 짝), 들여쓰기 언어(Python, YAML, Markdown, 일반 텍스트)는 [IndentChunkAnalyzer].
// - 큰 파일은 접기를 끈다 (PLAN.md §3.2 P3) — 분석이 글이 바뀔 때마다 문서 전체를 다시 본다.
// - [chunksToFold]·[foldAll]·[unfoldAll] 은 daylight-taskbench lib/editor/fold_plan.dart 에서 옮겼다 (달라진 곳 없음).
//
// 접으면 편집기의 줄 번호(index)는 "보이는 줄" 기준이 된다. 상태 줄·줄 이동·세션은 [realLineOf]·[revealLine] 으로
// 실제 줄 번호와 바꿔 쓴다.

import 'package:re_editor/re_editor.dart';

import 'file_language.dart';

/// 이 언어를 무엇으로 접는지. 큰 파일이면 접지 않는다.
CodeChunkAnalyzer chunkAnalyzerFor(FileLanguage language, {required bool enabled}) {
  if (!enabled) return const NonCodeChunkAnalyzer();
  return _indentLanguages.contains(language.id) ? const IndentChunkAnalyzer() : const DefaultCodeChunkAnalyzer();
}

const _indentLanguages = {'plain', 'python', 'yaml', 'markdown', 'makefile', 'properties'};

/// 들여쓰기로 구간을 나눈다: 어떤 줄 아래에 그보다 깊게 들여 쓴 줄이 이어지면 그 줄에서 접힌다.
/// 빈 줄은 구간 안에 들어가지만 구간 끝의 빈 줄은 접지 않는다. 탭은 4칸으로 센다.
class IndentChunkAnalyzer implements CodeChunkAnalyzer {
  const IndentChunkAnalyzer();

  @override
  List<CodeChunk> run(CodeLines codeLines) {
    final chunks = <CodeChunk>[];
    final stack = <(int line, int indent)>[];
    var lastNonEmpty = -1;
    void close(int belowIndent) {
      while (stack.isNotEmpty && stack.last.$2 >= belowIndent) {
        final (line, _) = stack.removeLast();
        // CodeChunk(index, end) 는 index+1 … end-1 을 숨긴다.
        if (lastNonEmpty > line) chunks.add(CodeChunk(line, lastNonEmpty + 1));
      }
    }

    for (var i = 0; i < codeLines.length; i++) {
      final indent = _indentOf(codeLines[i].text);
      if (indent < 0) continue; // 빈 줄
      close(indent);
      stack.add((i, indent));
      lastNonEmpty = i;
    }
    close(-1);
    chunks.sort((a, b) => a.index - b.index);
    return chunks;
  }

  /// 공백뿐인 줄이면 -1.
  static int _indentOf(String text) {
    var width = 0;
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c == 0x20) {
        width++;
      } else if (c == 0x09) {
        width += 4;
      } else {
        return width;
      }
    }
    return -1;
  }
}

/// 접을 구간을 고른다: 안쪽(깊이 1) 구간 + 안에 다른 구간이 없는 바깥 구간.
/// 클래스가 하나뿐인 파일에서 메서드 몸통이 접히고 클래스는 열려 있는 모양이 된다.
/// 중첩이 전혀 없으면 바깥 구간을 모두 접는다.
List<CodeChunk> chunksToFold(List<CodeChunk> chunks) {
  final depth1 = <CodeChunk>[];
  final leafOuter = <CodeChunk>[];
  final outer = <CodeChunk>[];
  var lastEnd = -1;
  CodeChunk? parent;
  for (final c in chunks) {
    if (c.index >= lastEnd) {
      outer.add(c);
      parent = c;
      lastEnd = c.end;
      continue;
    }
    // parent 안에 들어 있는 구간. 부모 바로 아래만 깊이 1로 센다.
    var nested = false;
    for (final o in chunks) {
      if (o != c && o.index > parent!.index && o.index < c.index && c.end <= o.end && o.end <= parent.end) {
        nested = true;
      }
    }
    if (!nested) depth1.add(c);
  }
  for (final o in outer) {
    final hasChild = chunks.any((c) => c != o && c.index > o.index && c.end <= o.end);
    if (!hasChild && o.canCollapse) leafOuter.add(o);
  }
  final picked = [...depth1, ...leafOuter];
  return (picked.isEmpty ? outer : picked)..sort((a, b) => a.index - b.index);
}

void foldAll(CodeChunkController? chunks) {
  if (chunks == null) return;
  // 뒤에서부터 접어야 앞쪽 구간의 줄 번호가 밀리지 않는다.
  for (final c in chunksToFold(chunks.value).reversed) {
    chunks.collapse(c.index);
  }
}

void unfoldAll(CodeLineEditingController editing, CodeChunkController? chunks) {
  if (chunks == null) return;
  // 펴면 안쪽에 접혀 있던 줄이 드러나므로, 접힌 줄이 없을 때까지 마지막 것부터 반복한다.
  for (var guard = 0; guard < 2000; guard++) {
    var found = -1;
    for (var i = editing.codeLines.length - 1; i >= 0; i--) {
      if (editing.codeLines[i].chunkParent) {
        found = i;
        break;
      }
    }
    if (found < 0) return;
    chunks.expand(found);
  }
}

/// 커서가 있는 가장 안쪽 구간을 접는다. 커서 줄이 접힌 줄이면 편다.
void toggleFoldAtCursor(CodeLineEditingController editing, CodeChunkController? chunks) {
  if (chunks == null) return;
  final line = editing.selection.extentIndex;
  if (editing.codeLines[line].chunkParent) {
    chunks.expand(line);
    return;
  }
  CodeChunk? inner;
  for (final c in chunks.value) {
    if (c.index <= line && line < c.end && c.canCollapse) {
      if (inner == null || c.index >= inner.index) inner = c;
    }
  }
  if (inner == null) return;
  chunks.collapse(inner.index);
  editing.selection = CodeLineSelection.collapsed(index: inner.index, offset: editing.codeLines[inner.index].length);
}

/// 보이는 줄 [index] 의 실제 줄 번호 (0부터). 접힌 줄이 없으면 그대로다.
int realLineOf(CodeLines lines, int index) {
  if (lines.lineCount == lines.length) return index;
  var real = 0;
  for (var i = 0; i < index && i < lines.length; i++) {
    real += lines[i].lineCount;
  }
  return real;
}

/// 실제 줄 [real] 이 보이는 줄 번호. 접힌 구간 안이면 그 구간의 첫 줄이다 (펴지 않는다).
int displayIndexOf(CodeLines lines, int real) {
  if (lines.lineCount == lines.length) return real.clamp(0, lines.length - 1);
  var start = 0;
  for (var i = 0; i < lines.length; i++) {
    final count = lines[i].lineCount;
    if (real < start + count) return i;
    start += count;
  }
  return lines.length - 1;
}

/// 접혀 있는 구간의 첫 줄들 (실제 줄 번호, 오름차순). 접힌 구간 안에 또 접힌 구간은 세지 않는다.
List<int> foldedLines(CodeLines lines) {
  if (lines.lineCount == lines.length) return const [];
  final out = <int>[];
  var real = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.chunkParent) out.add(real);
    real += line.lineCount;
  }
  return out;
}

/// 실제 줄 [real] 을 보이게 하고 그 보이는 줄 번호를 돌려준다. 접힌 구간 안이면 그 구간을 편다.
int revealLine(CodeLineEditingController editing, CodeChunkController? chunks, int real) {
  for (var guard = 0; guard < 2000; guard++) {
    final lines = editing.codeLines;
    var start = 0;
    var i = 0;
    for (; i < lines.length; i++) {
      final count = lines[i].lineCount;
      if (real < start + count) break;
      start += count;
    }
    if (i >= lines.length) return lines.length - 1;
    if (real == start || chunks == null) return i;
    chunks.expand(i); // real 이 i 줄에 접혀 있다.
  }
  return 0;
}
