// CSV·TSV 읽기 (FEATURES.md W-05). RFC 4180: 따옴표로 감싼 칸 안의 구분자·줄바꿈, `""` 는 따옴표 하나.
// 따옴표가 닫히지 않으면 끝까지 한 칸으로 두고 [CsvTable.unclosedQuoteRow] 로 알린다 (글은 바꾸지 않는다).
// 구분자는 쉼표·세미콜론·탭·세로줄 가운데 앞 줄들에서 줄마다 같은 수로 가장 많이 나오는 것 (Excel 의 유럽식 `;` 포함).

class CsvTable {
  const CsvTable({required this.delimiter, required this.rows, this.unclosedQuoteRow});

  final String delimiter;

  /// 칸들. 줄마다 칸 수가 다를 수 있다 (모자란 칸은 빈칸으로 본다).
  final List<List<String>> rows;

  /// 닫히지 않은 따옴표가 시작된 줄 (0부터). 없으면 null.
  final int? unclosedQuoteRow;

  int get columnCount => rows.fold(0, (m, r) => r.length > m ? r.length : m);
}

const csvDelimiters = [',', ';', '\t', '|'];

/// [text] 의 구분자. [preferTab] 이면(`.tsv`) 탭이 어느 줄에나 있을 때 탭.
String detectDelimiter(String text, {bool preferTab = false}) {
  final lines = <String>[];
  var start = 0;
  while (lines.length < 20 && start < text.length) {
    final end = text.indexOf('\n', start);
    final line = end < 0 ? text.substring(start) : text.substring(start, end);
    if (line.trim().isNotEmpty) lines.add(line);
    if (end < 0) break;
    start = end + 1;
  }
  if (lines.isEmpty) return preferTab ? '\t' : ',';
  int countOutsideQuotes(String line, String d) {
    var n = 0;
    var quoted = false;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') {
        quoted = !quoted;
      } else if (!quoted && c == d) {
        n++;
      }
    }
    return n;
  }

  if (preferTab && lines.every((l) => l.contains('\t'))) return '\t';
  var best = ',';
  var bestScore = -1.0;
  for (final d in csvDelimiters) {
    final counts = [for (final l in lines) countOutsideQuotes(l, d)];
    if (counts.every((c) => c == 0)) continue;
    // 가장 흔한 (0 이 아닌) 수가 나온 줄의 몫. 같으면 칸이 많은 쪽.
    final freq = <int, int>{};
    for (final c in counts) {
      if (c > 0) freq[c] = (freq[c] ?? 0) + 1;
    }
    final mode = freq.entries.reduce((a, b) => a.value > b.value || (a.value == b.value && a.key > b.key) ? a : b);
    final score = mode.value / lines.length + mode.key / 1000;
    if (score > bestScore) {
      bestScore = score;
      best = d;
    }
  }
  return best;
}

/// [text](줄끝 LF)를 칸으로 나눈다. 끝의 빈 줄 하나(파일 끝 줄바꿈)는 줄로 세지 않는다.
CsvTable parseCsv(String text, {required String delimiter}) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  var atCellStart = true;
  int? unclosed;
  final d = delimiter.codeUnitAt(0);
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (quoted) {
      if (c == 0x22) {
        if (i + 1 < text.length && text.codeUnitAt(i + 1) == 0x22) {
          cell.writeCharCode(0x22);
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.writeCharCode(c);
      }
      continue;
    }
    if (c == 0x22 && atCellStart) {
      quoted = true;
      atCellStart = false;
      unclosed = rows.length;
      continue;
    }
    if (c == d) {
      row.add(cell.toString());
      cell.clear();
      atCellStart = true;
    } else if (c == 0x0A) {
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
      atCellStart = true;
    } else {
      cell.writeCharCode(c);
      atCellStart = false;
    }
    if (!quoted) unclosed = null;
  }
  if (cell.isNotEmpty || row.isNotEmpty || quoted) {
    row.add(cell.toString());
    rows.add(row);
  }
  return CsvTable(delimiter: delimiter, rows: rows, unclosedQuoteRow: quoted ? unclosed : null);
}

/// 칸 값 비교: 둘 다 숫자면 숫자로, 아니면 대소문자를 가리지 않는 글자 순. 빈칸은 늘 뒤로.
int compareCells(String a, String b) {
  if (a.isEmpty || b.isEmpty) return a.isEmpty ? (b.isEmpty ? 0 : 1) : -1;
  final x = num.tryParse(a.trim()), y = num.tryParse(b.trim());
  if (x != null && y != null) return x.compareTo(y);
  return a.toLowerCase().compareTo(b.toLowerCase());
}
