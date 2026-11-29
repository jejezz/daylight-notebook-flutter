// 문서가 디스크에 어떤 모양으로 저장돼 있는지: 인코딩, BOM, 줄끝 (PLAN.md §4.4, FEATURES.md C-01~C-07).
// 사용자가 바꾸기 전까지 읽은 모양 그대로 저장한다 (FEATURES.md 원칙 3).

/// 지원하는 문자 인코딩. 이름(name)이 백업 메타에 저장되므로 바꾸지 않는다.
/// 자동 감지는 UTF-8·UTF-16·CP949 만 한다. 나머지(C-05)는 사용자가 골라 다시 열거나 바꿔 저장한다 (결정 22).
enum TextEncoding {
  utf8('UTF-8'),
  utf16le('UTF-16 LE'),
  utf16be('UTF-16 BE'),
  cp949('CP949'),
  shiftJis('Shift-JIS', detail: 'CP932'),
  gbk('GBK', detail: 'CP936'),
  big5('Big5', detail: 'CP950'),
  windows1250('Windows-1250', detail: 'Central European'),
  windows1251('Windows-1251', detail: 'Cyrillic'),
  windows1252('Windows-1252', detail: 'Western'),
  windows1253('Windows-1253', detail: 'Greek'),
  windows1254('Windows-1254', detail: 'Turkish'),
  windows1255('Windows-1255', detail: 'Hebrew'),
  windows1256('Windows-1256', detail: 'Arabic'),
  windows1257('Windows-1257', detail: 'Baltic'),
  windows1258('Windows-1258', detail: 'Vietnamese');

  const TextEncoding(this.label, {this.detail});

  /// 상태 줄에 보이는 이름 (번역하지 않는다).
  final String label;

  /// 고를 때 이름 옆에 보이는 설명 (코드 페이지·지역, 번역하지 않는다).
  final String? detail;

  /// BOM 을 붙일 수 있는 인코딩인지 (유니코드만).
  bool get supportsBom => this == utf8 || this == utf16le || this == utf16be;

  /// 상태 줄 메뉴에 바로 보이는 것. 나머지는 "그 밖의 인코딩…" 에서 고른다.
  bool get common => index <= cp949.index;

  /// Windows 코드 페이지 번호 (1250–1258). 그 밖은 null.
  int? get windowsPage => name.startsWith('windows') ? int.parse(name.substring(7)) : null;
}

enum LineEnding {
  lf('\n', 'LF'),
  crlf('\r\n', 'CRLF'),
  cr('\r', 'CR');

  const LineEnding(this.chars, this.label);

  final String chars;
  final String label;

  /// 줄끝이 하나도 없는 새 문서·한 줄 문서에 쓰는 기본값.
  static LineEnding platformDefault({required bool windows}) => windows ? crlf : lf;
}

/// 저장할 때 쓸 모양.
class TextFormat {
  const TextFormat({required this.encoding, this.bom = false, required this.lineEnding})
    : assert(
        !bom || encoding == TextEncoding.utf8 || encoding == TextEncoding.utf16le || encoding == TextEncoding.utf16be,
      );

  final TextEncoding encoding;
  final bool bom;
  final LineEnding lineEnding;

  TextFormat copyWith({TextEncoding? encoding, bool? bom, LineEnding? lineEnding}) {
    final next = encoding ?? this.encoding;
    return TextFormat(
      encoding: next,
      bom: next.supportsBom && (bom ?? this.bom),
      lineEnding: lineEnding ?? this.lineEnding,
    );
  }

  /// 상태 줄 표기. 예: `UTF-8 BOM`, `CP949`.
  String get encodingLabel => bom ? '${encoding.label} BOM' : encoding.label;

  @override
  bool operator ==(Object other) =>
      other is TextFormat && other.encoding == encoding && other.bom == bom && other.lineEnding == lineEnding;

  @override
  int get hashCode => Object.hash(encoding, bom, lineEnding);

  @override
  String toString() => 'TextFormat($encodingLabel, ${lineEnding.label})';
}
