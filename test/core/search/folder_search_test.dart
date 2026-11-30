import 'dart:io';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/search/folder_search.dart';
import 'package:daylight_notebook/core/search/glob.dart';
import 'package:daylight_notebook/core/search/search_query.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  group('globs', () {
    test('names, extensions, paths and **', () {
      final g = GlobSet.parse('*.dart; docs/**/*.md, build');
      expect(g.matches('a.dart', 'lib/a.dart'), isTrue);
      expect(g.matches('A.DART', 'A.DART'), isTrue, reason: 'case-insensitive');
      expect(g.matches('x.md', 'docs/x.md'), isTrue);
      expect(g.matches('x.md', 'docs/a/b/x.md'), isTrue);
      expect(g.matches('x.md', 'other/x.md'), isFalse);
      expect(g.matches('build', 'app/build'), isTrue);
      expect(g.matches('builder', 'builder'), isFalse);
      expect(GlobSet.parse(' , ').isEmpty, isTrue);
    });
  });

  group('folder search', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('dn_search_'));
    tearDown(() => deleteTempDir(root));

    void write(String relative, List<int> bytes) {
      final f = File('${root.path}/$relative');
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(bytes);
    }

    Future<(List<FileHits>, SearchDone)> run(
      SearchQuery q, {
      String include = '',
      String? exclude,
      int? maxBytes,
    }) async {
      final search = FolderSearch.start(
        q,
        FolderSearchOptions(
          root: root.path,
          include: include,
          exclude: exclude ?? defaultExcludes,
          maxFileBytes: maxBytes ?? 50 * 1024 * 1024,
        ),
      );
      final files = <FileHits>[];
      SearchDone? done;
      await for (final e in search.events) {
        if (e is FileHits) files.add(e);
        if (e is SearchDone) done = e;
      }
      return (files, done!);
    }

    test('finds in UTF-8, CP949 and UTF-16 files, skips binary, excluded and large ones', () async {
      File('${root.path}/a.txt').writeAsStringSync('hello 찾기\r\nsecond 찾기 찾기\r\n');
      write('sub/korean.txt', cp949Encode('메모장 찾기 문서\n').bytes!);
      final utf16 = '찾기 in utf16\n';
      write('sub/u16.txt', [
        0xFF,
        0xFE,
        for (final u in utf16.codeUnits) ...[u & 0xFF, u >> 8],
      ]);
      write('bin.dat', [0, 1, 2, 0, ...'찾기'.codeUnits.map((u) => u & 0xFF)]);
      File('${root.path}/node_modules/x/y.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('찾기');
      File('${root.path}/big.txt').writeAsStringSync('찾기 ${'x' * 2000}');

      final (files, done) = await run(const SearchQuery('찾기'), maxBytes: 1000);
      expect(
        [for (final f in files) (f.relative, f.matches)],
        [('a.txt', 3), ('sub/korean.txt', 1), ('sub/u16.txt', 1)],
      );
      expect(files[0].format.lineEnding, LineEnding.crlf);
      expect(files[0].hits.map((h) => h.line), [0, 1]);
      expect(files[1].format.encoding, TextEncoding.cp949);
      expect(files[2].format.encoding, TextEncoding.utf16le);
      expect(
        (done.scanned, done.matchedFiles, done.matches, done.skippedBinary, done.skippedLarge, done.cancelled),
        (5, 3, 5, 1, 1, false),
        reason: 'node_modules is not even entered',
      );
    });

    test('include filter, whole word and regex', () async {
      File('${root.path}/a.dart').writeAsStringSync('final count = 1;\naccount\n');
      File('${root.path}/b.md').writeAsStringSync('count\n');
      final (files, _) = await run(const SearchQuery('count', wholeWord: true), include: '*.dart');
      expect([for (final f in files) (f.relative, f.matches)], [('a.dart', 1)]);
      final (re, _) = await run(const SearchQuery(r'c\w+t', regex: true));
      expect([for (final f in re) f.relative], ['a.dart', 'b.md']);
    });

    test('a bad regex or a missing folder ends with an error', () async {
      final (_, bad) = await run(const SearchQuery('(', regex: true));
      expect(bad.error, isNotNull);
      root.deleteSync(recursive: true);
      final (_, missing) = await run(const SearchQuery('x'));
      expect(missing.error, contains('not found'));
      root.createSync();
    });

    test('cancel stops right away and keeps what came in', () async {
      for (var i = 0; i < 400; i++) {
        File('${root.path}/f$i.txt').writeAsStringSync('needle\n' * 50);
      }
      final search = FolderSearch.start(const SearchQuery('needle'), FolderSearchOptions(root: root.path));
      var files = 0;
      SearchDone? done;
      await for (final e in search.events) {
        if (e is FileHits && ++files == 3) search.cancel();
        if (e is SearchDone) done = e;
      }
      expect(done!.cancelled, isTrue);
      expect(files, lessThan(400));
    });
  });
}
