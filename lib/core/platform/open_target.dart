// 명령줄로 받은 "열 것" 하나 (FEATURES.md O-04): `파일`, `파일:줄`, `파일:줄:열`. 줄·열은 1부터 (컴파일러·grep 출력과 같다),
// 끝의 `:` 하나는 버린다 (`a.dart:12:5:` 처럼 붙여 넣은 오류 줄).
//
// 그 이름 그대로의 파일이 있으면 그것을 연다 — 이름에 `:12` 가 든 파일, Windows 의 `C:\…` 를 자르지 않는다.
// 없으면 끝의 `:숫자` 를 떼어 본다. 뗀 앞부분도 없으면 받은 그대로 두어 "열지 못함" 알림에 사용자가 친 이름이 보이게 한다.

import 'dart:io';

class OpenTarget {
  const OpenTarget(this.path, {this.line, this.column});

  final String path;

  /// 1부터. 없으면 세션의 커서를 그대로 둔다.
  final int? line;

  /// 1부터. [line] 이 있을 때만.
  final int? column;

  static final _suffix = RegExp(r'^(.+?):(\d+)(?::(\d+))?:?$');

  static bool _exists(String path) => FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;

  static OpenTarget parse(String arg, {bool Function(String path) exists = _exists}) {
    if (exists(arg)) return OpenTarget(arg);
    final m = _suffix.firstMatch(arg);
    if (m == null) return OpenTarget(arg);
    final path = m.group(1)!;
    // `C:12` 의 `C` 는 드라이브 이름이다.
    if (path.length < 2 || !exists(path)) return OpenTarget(arg);
    final line = int.parse(m.group(2)!);
    final column = m.group(3) == null ? null : int.parse(m.group(3)!);
    return OpenTarget(path, line: line < 1 ? 1 : line, column: column == null || column < 1 ? null : column);
  }

  @override
  bool operator ==(Object other) =>
      other is OpenTarget && other.path == path && other.line == line && other.column == column;

  @override
  int get hashCode => Object.hash(path, line, column);

  @override
  String toString() => [path, ?line, ?column].join(':');
}
