import 'dart:io';

import 'package:daylight_notebook/core/document/cp949.dart';
import 'package:daylight_notebook/core/search/folder_replace.dart';
import 'package:daylight_notebook/core/search/folder_search.dart';
import 'package:daylight_notebook/core/search/search_query.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_replace_'));
  tearDown(() => deleteTempDir(root));

  ReplaceTarget target(File f) {
    final s = f.statSync();
    return ReplaceTarget(path: f.path, modified: s.modified, length: s.size);
  }

  Future<List<FileReplaceResult>> run(List<File> files, SearchQuery q, String template) =>
      replaceInFiles([for (final f in files) target(f)], q, template, copiesDir: '${root.path}/copies');

  test('keeps encoding, BOM and line endings; regex groups work', () async {
    final utf = File('${root.path}/a.txt')..writeAsBytesSync([0xEF, 0xBB, 0xBF, ...'x=1\r\ny=2\r\n'.codeUnits]);
    final korean = File('${root.path}/k.txt')..writeAsBytesSync(cp949Encode('이름=홍길동\n').bytes!);
    final results = await run([utf, korean], const SearchQuery(r'([^=\s]+)=(\S+)', regex: true), r'$2 <- $1');
    expect([for (final r in results) (r.status, r.count)], [(ReplaceStatus.replaced, 2), (ReplaceStatus.replaced, 1)]);
    expect(utf.readAsBytesSync(), [0xEF, 0xBB, 0xBF, ...'1 <- x\r\n2 <- y\r\n'.codeUnits]);
    expect(korean.readAsBytesSync(), cp949Encode('홍길동 <- 이름\n').bytes);
  });

  test('a file changed since the search is skipped and left alone', () async {
    final f = File('${root.path}/a.txt')..writeAsStringSync('old');
    final t = target(f);
    f
      ..writeAsStringSync('old but longer')
      ..setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
    final results = await replaceInFiles([t], const SearchQuery('old'), 'new', copiesDir: '${root.path}/copies');
    expect(results.single.status, ReplaceStatus.changedOnDisk);
    expect(f.readAsStringSync(), 'old but longer');
  });

  test('text the encoding cannot hold is not written', () async {
    final f = File('${root.path}/k.txt')..writeAsBytesSync(cp949Encode('한글 문서\n').bytes!);
    final before = f.readAsBytesSync();
    final results = await run([f], const SearchQuery('문서'), '🙂');
    expect(results.single.status, ReplaceStatus.unencodable);
    expect(f.readAsBytesSync(), before);
  });

  test('no match and missing file are reported, not written', () async {
    final f = File('${root.path}/a.txt')..writeAsStringSync('abc');
    final t = target(f);
    expect((await run([f], const SearchQuery('zzz'), 'y')).single.status, ReplaceStatus.noMatches);
    f.deleteSync();
    final missing = await replaceInFiles([t], const SearchQuery('a'), 'b', copiesDir: '${root.path}/copies');
    expect(missing.single.status, ReplaceStatus.changedOnDisk);
  });

  test('folder search leaves out the paths it is told to skip', () async {
    final open = File('${root.path}/open.txt')..writeAsStringSync('needle');
    File('${root.path}/closed.txt').writeAsStringSync('needle');
    final search = FolderSearch.start(
      const SearchQuery('needle'),
      FolderSearchOptions(root: root.path, skipPaths: {open.absolute.path}),
    );
    final names = <String>[];
    await for (final e in search.events) {
      if (e is FileHits) names.add(e.relative);
    }
    expect(names, ['closed.txt']);
  });
}
