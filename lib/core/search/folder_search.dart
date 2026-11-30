// 폴더에서 찾기 (FEATURES.md Q-06). 다른 isolate 에서 폴더를 돌며 파일마다 결과를 바로 보낸다. 취소하면 isolate 를 끝낸다.
//
// - 파일은 문서를 열 때와 같은 규칙(decodeText)으로 인코딩을 판별해 읽는다 — CP949·UTF-16 파일도 찾는다.
// - 건너뛰는 것: 제외 규칙에 맞는 폴더·파일(그 아래로 내려가지 않음), 바이너리, [FolderSearchOptions.maxFileBytes] 보다
//   큰 파일, 읽지 못한 파일. 끝에 몇 개를 건너뛰었는지 알린다.
// - 심볼릭 링크는 따라가지 않는다 (돌고 도는 링크).
// - 일치가 [FolderSearchOptions.maxMatches] 개를 넘으면 멈춘다.

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../document/document_io.dart';
import '../document/text_codec.dart';
import '../document/text_format.dart';
import '../platform/file_paths.dart';
import 'glob.dart';
import 'search_query.dart';
import 'text_search.dart';

class FolderSearchOptions {
  const FolderSearchOptions({
    required this.root,
    this.include = '',
    this.exclude = defaultExcludes,
    this.maxFileBytes = DocumentLimits.hugeBytes,
    this.maxMatches = 100000,
    this.skipPaths = const {},
  });

  final String root;

  /// 비어 있으면 모든 파일. 예: "*.dart, *.md".
  final String include;
  final String exclude;
  final int maxFileBytes;
  final int maxMatches;

  /// 디스크에서 읽지 않을 파일 (열려 있어 편집기의 글로 따로 찾는 것). 절대 경로.
  final Set<String> skipPaths;

  Map<String, Object> toJson() => {
    'r': root,
    'i': include,
    'e': exclude,
    'b': maxFileBytes,
    'm': maxMatches,
    'k': [...skipPaths],
  };

  static FolderSearchOptions fromJson(Map<Object?, Object?> j) => FolderSearchOptions(
    root: j['r']! as String,
    include: j['i']! as String,
    exclude: j['e']! as String,
    maxFileBytes: j['b']! as int,
    maxMatches: j['m']! as int,
    skipPaths: {...(j['k']! as List).cast<String>()},
  );
}

sealed class FolderSearchEvent {}

/// 일치가 있는 파일 하나.
final class FileHits extends FolderSearchEvent {
  FileHits({
    required this.path,
    required this.relative,
    required this.format,
    required this.hits,
    required this.matches,
    required this.modified,
    required this.length,
    this.documentId,
  });

  /// 디스크의 파일. 이름 없는 열린 문서면 빈 글.
  final String path;

  /// 검색 폴더 기준, 구분자 `/`.
  final String relative;
  final TextFormat format;
  final List<LineHit> hits;
  final int matches;

  /// 찾을 때의 디스크 상태. 바꾸기 전에 그 사이 바뀌었는지 본다.
  final DateTime modified;
  final int length;

  /// 열린 문서의 글에서 찾았으면 그 문서 id (Q-05, 저장하지 않은 편집). 바꾸기도 편집기에서 한다.
  final String? documentId;

  /// 목록에서 이 결과를 가리키는 이름.
  String get key => documentId ?? path;
}

final class SearchProgress extends FolderSearchEvent {
  SearchProgress(this.scanned, this.matchedFiles, this.matches);

  final int scanned;
  final int matchedFiles;
  final int matches;
}

final class SearchDone extends FolderSearchEvent {
  SearchDone({
    required this.scanned,
    required this.matchedFiles,
    required this.matches,
    required this.skippedBinary,
    required this.skippedLarge,
    required this.unreadable,
    required this.elapsed,
    this.limitReached = false,
    this.cancelled = false,
    this.error,
  });

  final int scanned;
  final int matchedFiles;
  final int matches;
  final int skippedBinary;
  final int skippedLarge;
  final int unreadable;
  final Duration elapsed;
  final bool limitReached;
  final bool cancelled;

  /// 검색 폴더가 없거나 정규식이 틀렸을 때.
  final String? error;
}

/// 진행 중인 검색 하나.
class FolderSearch {
  FolderSearch._(this._controller);

  final StreamController<FolderSearchEvent> _controller;
  Isolate? _isolate;
  ReceivePort? _port;
  final _watch = Stopwatch()..start();
  var _last = SearchProgress(0, 0, 0);
  var _finished = false;

  Stream<FolderSearchEvent> get events => _controller.stream;
  bool get finished => _finished;

  /// 검색을 시작한다. 결과는 [events] 로 온다 (마지막은 언제나 [SearchDone]).
  static FolderSearch start(SearchQuery query, FolderSearchOptions options) {
    final search = FolderSearch._(StreamController<FolderSearchEvent>());
    unawaited(search._spawn(query, options));
    return search;
  }

  Future<void> _spawn(SearchQuery query, FolderSearchOptions options) async {
    final port = ReceivePort();
    _port = port;
    port.listen(_onMessage);
    try {
      _isolate = await Isolate.spawn(_entry, (port.sendPort, query.toJson(), options.toJson()));
      if (_finished) _kill();
    } on Object catch (e) {
      _finish(
        SearchDone(
          scanned: 0,
          matchedFiles: 0,
          matches: 0,
          skippedBinary: 0,
          skippedLarge: 0,
          unreadable: 0,
          elapsed: _watch.elapsed,
          error: '$e',
        ),
      );
    }
  }

  void _onMessage(Object? message) {
    if (_finished || message is! Map) return;
    final event = _decode(message, _watch.elapsed);
    if (event is SearchProgress) _last = event;
    if (event is SearchDone) {
      _finish(event);
    } else {
      _controller.add(event);
    }
  }

  /// 파일 하나를 읽는 도중에는 죽이지 않는다: 쥔 채 죽으면 Windows 에서 그 파일이 앱이 끝날 때까지 잠긴다.
  /// 검색 isolate 는 파일 사이에서 이벤트 루프에 돌아온다.
  void _kill() => _isolate?.kill(priority: Isolate.beforeNextEvent);

  /// 멈춘다. 그때까지 받은 결과는 그대로이고, 취소됨으로 끝난다.
  void cancel() {
    if (_finished) return;
    _kill();
    _finish(
      SearchDone(
        scanned: _last.scanned,
        matchedFiles: _last.matchedFiles,
        matches: _last.matches,
        skippedBinary: 0,
        skippedLarge: 0,
        unreadable: 0,
        elapsed: _watch.elapsed,
        cancelled: true,
      ),
    );
  }

  void _finish(SearchDone done) {
    if (_finished) return;
    _finished = true;
    _controller.add(done);
    unawaited(_controller.close());
    _port?.close();
  }

  static FolderSearchEvent _decode(Map<Object?, Object?> m, Duration elapsed) => switch (m['t']) {
    'f' => FileHits(
      path: m['path']! as String,
      relative: m['rel']! as String,
      format: TextFormat(
        encoding: TextEncoding.values[m['enc']! as int],
        bom: m['bom']! as bool,
        lineEnding: LineEnding.values[m['le']! as int],
      ),
      hits: [for (final h in m['hits']! as List) LineHit.fromJson(h as Map)],
      matches: m['n']! as int,
      modified: DateTime.fromMicrosecondsSinceEpoch(m['mod']! as int),
      length: m['len']! as int,
    ),
    'p' => SearchProgress(m['s']! as int, m['f']! as int, m['n']! as int),
    _ => SearchDone(
      scanned: m['s']! as int,
      matchedFiles: m['f']! as int,
      matches: m['n']! as int,
      skippedBinary: m['bin']! as int,
      skippedLarge: m['big']! as int,
      unreadable: m['bad']! as int,
      elapsed: elapsed,
      limitReached: m['lim']! as bool,
      error: m['err'] as String?,
    ),
  };
}

// ── isolate 안 ─────────────────────────────────────────────

Future<void> _entry((SendPort, Map<String, Object>, Map<String, Object>) args) async {
  final (out, q, o) = args;
  final query = SearchQuery.fromJson(q);
  final options = FolderSearchOptions.fromJson(o);
  var scanned = 0, matchedFiles = 0, matches = 0, binary = 0, large = 0, bad = 0;
  var limit = false;
  final progress = Stopwatch()..start();

  void done([String? error]) => out.send({
    't': 'd',
    's': scanned,
    'f': matchedFiles,
    'n': matches,
    'bin': binary,
    'big': large,
    'bad': bad,
    'lim': limit,
    'err': error,
  });

  final RegExp re;
  try {
    re = query.compile();
  } on FormatException catch (e) {
    return done(e.message);
  }
  final root = Directory(canonicalPath(options.root));
  if (!root.existsSync()) return done('not found: ${options.root}');
  final include = GlobSet.parse(options.include);
  final exclude = GlobSet.parse(options.exclude);
  final rootPath = root.path;
  final skip = {for (final p in options.skipPaths) pathKey(p)};

  String relativeOf(String path) {
    var r = path.length > rootPath.length ? path.substring(rootPath.length) : '';
    r = r.replaceAll(r'\', '/');
    return r.startsWith('/') ? r.substring(1) : r;
  }

  void searchFile(File file, String name, String relative) {
    scanned++;
    try {
      final stat = file.statSync();
      if (stat.size > options.maxFileBytes) {
        large++;
        return;
      }
      final decoded = decodeText(file.readAsBytesSync());
      if (decoded.problem == DecodeProblem.binary) {
        binary++;
        return;
      }
      final (hits, n, truncated) = findInText(decoded.text, re, limit: options.maxMatches - matches);
      if (n > 0) {
        matchedFiles++;
        matches += n;
        out.send({
          't': 'f',
          'path': file.path,
          'rel': relative,
          'enc': decoded.format.encoding.index,
          'bom': decoded.format.bom,
          'le': decoded.format.lineEnding.index,
          'hits': [for (final h in hits) h.toJson()],
          'n': n,
          'mod': stat.modified.microsecondsSinceEpoch,
          'len': stat.size,
        });
      }
      if (truncated) limit = true;
    } on FileSystemException {
      bad++;
    }
  }

  // 깊이 우선, 이름순 (결과 순서가 실행마다 같게).
  final sinceYield = Stopwatch()..start();
  Future<void> walk(Directory dir) async {
    final List<FileSystemEntity> entries;
    try {
      entries = dir.listSync(followLinks: false)..sort((a, b) => a.path.compareTo(b.path));
    } on FileSystemException {
      bad++;
      return;
    }
    for (final e in entries) {
      if (limit) return;
      final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => e.path);
      final relative = relativeOf(e.path);
      if (exclude.matches(name, relative)) continue;
      if (e is Directory) {
        await walk(e);
      } else if (e is File) {
        if (!include.isEmpty && !include.matches(name, relative)) continue;
        if (skip.isNotEmpty && skip.contains(pathKey(e.path))) continue;
        // 멈추라는 요청을 받는 자리 (파일을 쥐고 있지 않을 때).
        if (sinceYield.elapsedMilliseconds >= 10) {
          await Future<void>.delayed(Duration.zero);
          sinceYield.reset();
        }
        searchFile(e, name, relative);
        if (progress.elapsedMilliseconds >= 100) {
          progress.reset();
          out.send({'t': 'p', 's': scanned, 'f': matchedFiles, 'n': matches});
        }
      }
    }
  }

  await walk(root);
  done();
}
