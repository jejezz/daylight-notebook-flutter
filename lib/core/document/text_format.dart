// 문서가 디스크에 어떤 모양으로 저장돼 있는지: 인코딩, BOM, 줄끝 (PLAN.md §4.4, FEATURES.md C-01~C-07).
// 사용자가 바꾸기 전까지 읽은 모양 그대로 저장한다 (FEATURES.md 원칙 3).

/// 지원하는 문자 인코딩. C-05(그 밖의 인코딩)는 M2 에서 더한다.
enum TextEncoding {
  utf8('UTF-8'),
  utf16le('UTF-16 LE'),
  utf16be('UTF-16 BE'),
  cp949('CP949');

  const TextEncoding(this.label);

  /// 상태 줄에 보이는 이름 (번역하지 않는다).
  final String label;

  /// BOM 을 붙일 수 있는 인코딩인지.
  bool get supportsBom => this != cp949;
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
    : assert(!bom || encoding != TextEncoding.cp949);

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
