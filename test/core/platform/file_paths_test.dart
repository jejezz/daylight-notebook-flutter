import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/file_paths.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  group('Windows paths', () {
    String canon(String path) => canonicalPath(path, windows: true, currentDirectory: r'D:\work\here');

    test('separators, dot segments and the drive letter are made uniform', () {
      expect(canon('c:/a/b.txt'), r'C:\a\b.txt');
      expect(canon(r'C:\a\\.\x\..\b.txt'), r'C:\a\b.txt');
      expect(canon(r'C:\a\'), r'C:\a');
      expect(canon('c:/'), r'C:\');
      expect(canon(r'C:\..\..\a'), r'C:\a');
    });

    test('relative and rooted paths start from the current directory', () {
      expect(canon('a.txt'), r'D:\work\here\a.txt');
      expect(canon('../a.txt'), r'D:\work\a.txt');
      expect(canon(r'\a.txt'), r'D:\a.txt');
    });

    test('shares keep their server and share name', () {
      expect(canon('//server/share/dir/../a.txt'), r'\\server\share\a.txt');
      expect(canon(r'\\server\share'), r'\\server\share');
      expect(canonicalPath(r'\a', windows: true, currentDirectory: r'\\server\share\dir'), r'\\server\share\a');
    });

    test('what cannot be resolved is left as it is', () {
      expect(canon(''), '');
      expect(canon('C:a.txt'), 'C:a.txt');
      expect(canon(r'\\?\C:\a\..\b'), r'\\?\C:\a\..\b');
    });

    test('the same file ignores case and spelling', () {
      expect(samePath(r'C:\A\b.TXT', 'c:/a/./B.txt', windows: true), isTrue);
      expect(samePath(r'C:\a\b.txt', r'C:\a\c.txt', windows: true), isFalse);
    });

    test('relative path inside a folder', () {
      expect(relativeWithin('c:/Proj', r'C:\proj\Lib\a.dart', windows: true), 'Lib/a.dart');
      expect(relativeWithin(r'C:\', r'C:\a.txt', windows: true), 'a.txt');
      expect(relativeWithin(r'C:\proj', r'C:\project\a.txt', windows: true), isNull);
      expect(relativeWithin(r'C:\proj', r'C:\proj', windows: true), isNull);
    });
  });

  group('macOS·Linux paths', () {
    String canon(String path) => canonicalPath(path, windows: false, currentDirectory: '/home/me');

    test('only relative paths change; `..` and case stay', () {
      expect(canon('/a/../B.txt'), '/a/../B.txt');
      expect(canon('a.txt'), '/home/me/a.txt');
      expect(samePath('/a/b.txt', '/a/B.txt', windows: false), isFalse);
    });

    test('relative path inside a folder', () {
      expect(relativeWithin('/proj/', '/proj/lib/a.dart', windows: false), 'lib/a.dart');
      expect(relativeWithin('/', '/a.txt', windows: false), 'a.txt');
      expect(relativeWithin('/proj', '/Proj/a.txt', windows: false), isNull);
    });
  });

  test('Windows: a file opened under another spelling goes to the same tab', () async {
    final root = Directory.systemTemp.createTempSync('dn_paths_');
    addTearDown(() => deleteTempDir(root));
    File('${root.path}\\Note.txt').writeAsStringSync('a');
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}\\copies')));
    addTearDown(ws.dispose);

    final first = await ws.open('${root.path}\\Note.txt');
    final again = await ws.open('${root.path.replaceAll(r'\', '/')}/./note.TXT');
    expect(again, same(first));
    expect(ws.documents, hasLength(1));
  }, skip: Platform.isWindows ? false : 'Windows paths');
}
