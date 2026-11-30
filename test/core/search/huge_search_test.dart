import 'dart:async';
import 'dart:io';

import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/core/search/huge_search.dart';
import 'package:daylight_notebook/core/search/search_query.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_hsearch_'));
  tearDown(() => deleteTempDir(root));

  Future<(List<HugeHit>, bool)> run(
    File f,
    SearchQuery q, {
    TextEncoding e = TextEncoding.utf8,
    int max = 100000,
  }) async {
    final hits = <HugeHit>[];
    final done = Completer<bool>();
    await searchHugeFile(
      f.path,
      encoding: e,
      query: q,
      maxHits: max,
      onProgress: (p) {
        hits.addAll(p.hits);
        if (p.done) done.complete(p.truncated);
      },
    );
    return (hits, await done.future);
  }

  test('finds every match with its line and column, across 4 MB chunks, CRLF included', () async {
    final f = File('${root.path}/a.log');
    final sink = f.openSync(mode: FileMode.write);
    for (var i = 0; i < 200000; i++) {
      sink.writeStringSync(i % 50000 == 7 ? 'line $i has ERROR here\r\n' : 'line $i fine 한글\r\n');
    }
    sink.closeSync();
    expect(f.lengthSync(), greaterThan(4 * 1024 * 1024));
    final (hits, truncated) = await run(f, const SearchQuery('error'));
    expect(truncated, isFalse);
    expect(hits, [
      for (final i in [7, 50007, 100007, 150007]) HugeHit(i, 'line $i has '.length, 5),
    ]);
  });

  test('case, whole word and regex follow the folder search rules; matches stay inside a line', () async {
    final f = File('${root.path}/b.txt')..writeAsStringSync('Error error\nterrorism\n값=12\nend');
    expect((await run(f, const SearchQuery('Error', caseSensitive: true))).$1, [const HugeHit(0, 0, 5)]);
    expect((await run(f, const SearchQuery('error', wholeWord: true))).$1, hasLength(2));
    expect((await run(f, const SearchQuery(r'=\d+', regex: true))).$1, [const HugeHit(2, 1, 3)]);
    expect((await run(f, const SearchQuery(r'error\nterror', regex: true))).$1, isEmpty);
    expect((await run(f, const SearchQuery('end'))).$1, [const HugeHit(3, 0, 3)], reason: 'last line without newline');
  });

  test('stops at the hit limit and says so; UTF-16 works', () async {
    final f = File('${root.path}/c.txt')..writeAsStringSync('x\n' * 100);
    final (hits, truncated) = await run(f, const SearchQuery('x'), max: 10);
    expect((hits.length, truncated), (10, true));

    final text = '하나\n둘 찾기\n셋';
    final units = <int>[];
    for (final c in text.codeUnits) {
      units.addAll([c & 0xFF, c >> 8]);
    }
    final g = File('${root.path}/u16.txt')..writeAsBytesSync(units);
    expect((await run(g, const SearchQuery('찾기'), e: TextEncoding.utf16le)).$1, [const HugeHit(1, 2, 2)]);
  });

  test('stopping the search leaves the file free to delete (Windows locks a file a dead isolate held)', () async {
    final f = File('${root.path}/big.log')..writeAsStringSync('a line of a log file\n' * 2000000); // 40 MB
    final stop = await searchHugeFile(
      f.path,
      encoding: TextEncoding.utf8,
      query: const SearchQuery('absent'),
      onProgress: (_) {},
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    stop();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    f.deleteSync();
  });
}
