// 폴더 검색의 포함·제외 규칙 (Q-06). `*`(경로 구분자 빼고 아무거나), `?`(한 글자), `**`(구분자 포함 아무거나).
// `/` 가 없는 규칙은 이름에, 있으면 검색 폴더 기준 상대 경로(구분자 `/`)에 맞춘다. 대소문자는 가리지 않는다.
// 여러 규칙은 쉼표·세미콜론·줄바꿈으로 나눈다: "*.dart, *.md".

class GlobSet {
  GlobSet(Iterable<String> patterns)
    : _patterns = [
        for (final p in patterns)
          if (p.trim().isNotEmpty) _Glob(p.trim()),
      ];

  /// "*.dart, *.md" 처럼 적은 글에서.
  factory GlobSet.parse(String text) => GlobSet(text.split(RegExp(r'[,;\n]')));

  final List<_Glob> _patterns;

  bool get isEmpty => _patterns.isEmpty;

  /// [name] 은 파일·폴더 이름, [relative] 는 검색 폴더 기준 경로 (`a/b/c.txt`).
  bool matches(String name, String relative) => _patterns.any((g) => g.matches(name, relative));
}

class _Glob {
  _Glob(String pattern) : _onPath = pattern.contains('/'), _re = RegExp(_toRegExp(pattern), caseSensitive: false);

  final bool _onPath;
  final RegExp _re;

  bool matches(String name, String relative) => _re.hasMatch(_onPath ? relative : name);

  static String _toRegExp(String glob) {
    var g = glob;
    if (g.startsWith('/')) g = g.substring(1);
    if (g.endsWith('/')) g = g.substring(0, g.length - 1);
    final out = StringBuffer('^');
    for (var i = 0; i < g.length; i++) {
      final c = g[i];
      if (c == '*') {
        if (i + 1 < g.length && g[i + 1] == '*') {
          // "**/" 는 폴더 0개 이상.
          if (i + 2 < g.length && g[i + 2] == '/') {
            out.write('(?:.*/)?');
            i += 2;
          } else {
            out.write('.*');
            i++;
          }
        } else {
          out.write('[^/]*');
        }
      } else if (c == '?') {
        out.write('[^/]');
      } else {
        out.write(RegExp.escape(c));
      }
    }
    out.write(r'$');
    return out.toString();
  }
}

/// 처음 제외 규칙. 화면에서 고칠 수 있다.
const defaultExcludes = '.git, .hg, .svn, node_modules, .dart_tool, build, Pods, DerivedData, __pycache__, .venv';
