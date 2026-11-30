// 폴더 검색 속도 (Q-06). AOT 로 재야 앱과 비슷하다:
//   dart compile exe tool/perf/folder_search_bench.dart -o /tmp/fsb && /tmp/fsb <폴더> <찾을 말> [include]

import 'dart:io';

import 'package:daylight_notebook/core/search/folder_search.dart';
import 'package:daylight_notebook/core/search/search_query.dart';

Future<void> main(List<String> args) async {
  final search = FolderSearch.start(
    SearchQuery(args[1]),
    FolderSearchOptions(root: args[0], include: args.length > 2 ? args[2] : ''),
  );
  final watch = Stopwatch()..start();
  Duration? first;
  await for (final e in search.events) {
    if (e is FileHits) first ??= watch.elapsed;
    if (e is SearchDone) {
      stdout.writeln(
        'files ${e.scanned}, matched ${e.matchedFiles}, matches ${e.matches}, binary ${e.skippedBinary}, '
        'large ${e.skippedLarge}, unreadable ${e.unreadable}, limit ${e.limitReached} — '
        'first result ${first?.inMilliseconds} ms, done ${watch.elapsedMilliseconds} ms, RSS ${ProcessInfo.maxRss ~/ 1048576} MB',
      );
    }
  }
}
