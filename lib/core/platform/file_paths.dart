// 파일 경로를 한 가지 모양으로 맞추고 같은 파일인지 본다. 경로는 파일 선택창·끌어다 놓기·명령줄·세션·폴더 검색에서
// 오는데 Windows 에서는 같은 파일이 `C:/a/b.txt`, `c:\a\B.txt`, `C:\a\.\b.txt` 로 올 수 있다. 글자 그대로 비교하면
// 같은 파일이 탭 두 개로 열리고, 폴더에서 바꾸기가 열린 파일을 디스크에서 따로 고친다.
//
// - Windows: 절대 경로, 구분자 `\`, 겹친 구분자와 `.`·`..` 정리, 드라이브 글자 대문자. 비교는 대소문자를 가리지 않는다.
// - macOS·Linux: 상대 경로만 절대 경로로. `..` 는 심볼릭 링크를 지나면 뜻이 달라져 그대로 두고, 비교는 글자 그대로.
//
// 디스크를 읽지 않는다 (심볼릭 링크·8.3 짧은 이름은 따라가지 않는다).

import 'dart:io';

/// [path] 를 한 가지 모양으로. [windows]·[currentDirectory] 는 시험이 정한다.
String canonicalPath(String path, {bool? windows, String? currentDirectory}) {
  if (path.isEmpty) return path;
  String cwd() => currentDirectory ?? Directory.current.path;
  if (!(windows ?? Platform.isWindows)) {
    if (path.startsWith('/')) return path;
    final base = cwd();
    return base.endsWith('/') ? '$base$path' : '$base/$path';
  }

  var p = path.replaceAll('/', r'\');
  // `\\?\…`·`\\.\…` 는 Windows 가 글자 그대로 읽는 경로다.
  if (p.startsWith(r'\\?\') || p.startsWith(r'\\.\')) return p;

  final unc = _unc.firstMatch(p);
  if (unc == null && !_drive.hasMatch(p)) {
    // `C:a` (드라이브의 현재 폴더 기준)는 알 수 없어 그대로 둔다.
    if (_driveRelative.hasMatch(p)) return path;
    final base = cwd().replaceAll('/', r'\');
    if (p.startsWith(r'\')) {
      // `\a`: 현재 드라이브(또는 공유)의 뿌리부터.
      final root = _unc.firstMatch(base)?.group(0) ?? (_drive.hasMatch(base) ? base.substring(0, 2) : '');
      p = '$root$p';
    } else {
      p = base.endsWith(r'\') ? '$base$p' : '$base\\$p';
    }
  }

  final String root;
  if (_unc.firstMatch(p) case final m?) {
    root = m.group(0)!;
  } else if (_drive.hasMatch(p)) {
    root = p.substring(0, 2).toUpperCase();
  } else {
    return p;
  }

  final parts = <String>[];
  for (final part in p.substring(root.length).split(r'\')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  if (parts.isNotEmpty) return '$root\\${parts.join(r'\')}';
  return root.endsWith(':') ? '$root\\' : root;
}

final _unc = RegExp(r'^\\\\[^\\]+\\[^\\]+');
final _drive = RegExp(r'^[A-Za-z]:\\');
final _driveRelative = RegExp(r'^[A-Za-z]:');

/// 같은 파일을 가리키는 경로면 같은 값 (집합·맵의 키).
String pathKey(String path, {bool? windows, String? currentDirectory}) {
  final win = windows ?? Platform.isWindows;
  final c = canonicalPath(path, windows: win, currentDirectory: currentDirectory);
  return win ? c.toLowerCase() : c;
}

/// [path] 가 [root] 폴더 안이면 그 아래의 상대 경로(구분자 `/`), 아니면 null.
String? relativeWithin(String root, String path, {bool? windows, String? currentDirectory}) {
  final win = windows ?? Platform.isWindows;
  final separator = win ? r'\' : '/';
  var prefix = canonicalPath(root, windows: win, currentDirectory: currentDirectory);
  if (!prefix.endsWith(separator)) prefix = '$prefix$separator';
  final full = canonicalPath(path, windows: win, currentDirectory: currentDirectory);
  if (full.length <= prefix.length) return null;
  final head = full.substring(0, prefix.length);
  if (win ? head.toLowerCase() != prefix.toLowerCase() : head != prefix) return null;
  final rest = full.substring(prefix.length);
  return win ? rest.replaceAll(r'\', '/') : rest;
}

/// 두 경로가 같은 파일을 가리키는지.
bool samePath(String a, String b, {bool? windows, String? currentDirectory}) =>
    a == b ||
    pathKey(a, windows: windows, currentDirectory: currentDirectory) ==
        pathKey(b, windows: windows, currentDirectory: currentDirectory);
