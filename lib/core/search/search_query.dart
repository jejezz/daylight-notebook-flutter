// 무엇을 찾는가 (FEATURES.md Q-02, Q-03). 문서 안 찾기·열린 문서·폴더 검색이 같은 규칙을 쓴다. Flutter 에 의존하지 않는다.
//
// - 정규식이 아니면 글자 그대로 찾는다.
// - 단어 단위: 앞뒤가 단어 글자(영문·숫자·_, 라틴 확장·그리스·키릴·가나·한자·한글)가 아닐 때만. 정규식의 유니코드 모드는
//   쓰지 않는다 — 사용자가 흔히 쓰는 `\-` 같은 이스케이프를 막는다.
// - ^ 와 $ 는 줄마다 (multiLine).
// - 정규식의 `\w`·`\W`·`\b`·`\B` 는 한글 등도 단어 글자로 본다 (Notepad++ 와 같다, PLAN 결정 20). Dart(JavaScript) 정규식은
//   영문·숫자·_ 만 보므로 컴파일 전에 같은 단어 글자 묶음으로 바꿔 쓴다 ([widenWordClasses]).

const _wordChars = r'A-Za-z0-9_À-ɏͰ-ϿЀ-ӿᄀ-ᇿ぀-ヿ㄰-㆏㐀-鿿가-힣豈-﫿';

class SearchQuery {
  const SearchQuery(this.pattern, {this.caseSensitive = false, this.regex = false, this.wholeWord = false});

  final String pattern;
  final bool caseSensitive;
  final bool regex;
  final bool wholeWord;

  bool get isEmpty => pattern.isEmpty;

  /// 정규식이 틀렸으면 [FormatException].
  RegExp compile() {
    var source = regex ? widenWordClasses(pattern) : RegExp.escape(pattern);
    if (wholeWord) source = '(?<![$_wordChars])(?:$source)(?![$_wordChars])';
    return RegExp(source, caseSensitive: caseSensitive, multiLine: true);
  }

  /// 정규식 오류 문구, 괜찮으면 null.
  String? get error {
    if (!regex || pattern.isEmpty) return null;
    try {
      compile();
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  /// isolate 로 넘길 때.
  Map<String, Object> toJson() => {'p': pattern, 'c': caseSensitive, 'r': regex, 'w': wholeWord};

  static SearchQuery fromJson(Map<Object?, Object?> j) => SearchQuery(
    j['p']! as String,
    caseSensitive: j['c']! as bool,
    regex: j['r']! as bool,
    wholeWord: j['w']! as bool,
  );

  @override
  bool operator ==(Object other) =>
      other is SearchQuery &&
      other.pattern == pattern &&
      other.caseSensitive == caseSensitive &&
      other.regex == regex &&
      other.wholeWord == wholeWord;

  @override
  int get hashCode => Object.hash(pattern, caseSensitive, regex, wholeWord);
}

/// 정규식 [pattern] 의 `\w`·`\W`·`\b`·`\B` 를 한글 등을 포함한 단어 글자 묶음으로 바꾼다.
///
/// - 묶음(`[...]`) 밖: `\w` → `[단어]`, `\W` → `[^단어]`, `\b`·`\B` → 단어 글자 기준의 앞뒤 보기.
/// - 묶음 안: `\w` → 단어 글자 범위 (`[\w-]` 도 된다). `\W` 는 묶음 안에서 뒤집을 수 없어 그대로 둔다.
///   묶음 안의 `\b` 는 백스페이스라 그대로 둔다.
/// - `\\w` 처럼 이스케이프된 역슬래시 뒤의 글자는 건드리지 않는다.
String widenWordClasses(String pattern) {
  if (!pattern.contains(r'\')) return pattern;
  const word = '[$_wordChars]';
  const boundary = '(?:(?<=$word)(?!$word)|(?<!$word)(?=$word))';
  const notBoundary = '(?:(?<=$word)(?=$word)|(?<!$word)(?!$word))';
  final out = StringBuffer();
  var inClass = false;
  for (var i = 0; i < pattern.length; i++) {
    final c = pattern[i];
    if (c == r'\' && i + 1 < pattern.length) {
      final n = pattern[i + 1];
      i++;
      if (inClass) {
        out.write(n == 'w' ? _wordChars : '\\$n');
      } else {
        out.write(switch (n) {
          'w' => word,
          'W' => '[^$_wordChars]',
          'b' => boundary,
          'B' => notBoundary,
          _ => '\\$n',
        });
      }
      continue;
    }
    // 묶음의 시작과 끝은 Dart(JavaScript) 규칙 그대로: `[]` 는 빈 묶음이다.
    if (!inClass && c == '[') {
      inClass = true;
    } else if (inClass && c == ']') {
      inClass = false;
    }
    out.write(c);
  }
  return out.toString();
}

/// 바꿀 글. 정규식이면 [template] 의 `$1`…`$99`, `$&`(`$0`), `$$`, `\n`, `\t`, `\r`, `\\` 를 푼다 (Q-03).
/// 없는 그룹 번호는 빈 글이 된다. 정규식이 아니면 글자 그대로다.
String expandReplacement(String template, Match match, {required bool regex}) {
  if (!regex) return template;
  final out = StringBuffer();
  for (var i = 0; i < template.length; i++) {
    final c = template[i];
    if (c == r'\' && i + 1 < template.length) {
      final n = template[i + 1];
      final escaped = switch (n) {
        'n' => '\n',
        't' => '\t',
        'r' => '\r',
        r'\' => r'\',
        _ => null,
      };
      if (escaped != null) {
        out.write(escaped);
        i++;
        continue;
      }
    } else if (c == r'$' && i + 1 < template.length) {
      final n = template[i + 1];
      if (n == r'$') {
        out.write(r'$');
        i++;
        continue;
      }
      if (n == '&') {
        out.write(match[0]);
        i++;
        continue;
      }
      final d1 = _digit(n);
      if (d1 != null) {
        // 두 자리 그룹이 있으면 두 자리로 읽는다 ($10), 없으면 한 자리 ($1 다음에 0).
        final d2 = i + 2 < template.length ? _digit(template[i + 2]) : null;
        if (d2 != null && d1 * 10 + d2 <= match.groupCount) {
          out.write(match[d1 * 10 + d2] ?? '');
          i += 2;
        } else {
          out.write(d1 <= match.groupCount ? (match[d1] ?? '') : '');
          i++;
        }
        continue;
      }
    }
    out.write(c);
  }
  return out.toString();
}

int? _digit(String c) {
  final u = c.codeUnitAt(0);
  return u >= 0x30 && u <= 0x39 ? u - 0x30 : null;
}

/// [text] 의 일치를 모두 바꾼 글과 바꾼 수. 빈 일치는 건너뛴다.
(String, int) replaceAllIn(String text, RegExp re, String template, {required bool regex}) {
  var count = 0;
  final out = text.replaceAllMapped(re, (m) {
    if (m.end == m.start) return '';
    count++;
    return expandReplacement(template, m, regex: regex);
  });
  return (out, count);
}
