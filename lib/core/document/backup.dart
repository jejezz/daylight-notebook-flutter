// 저장하지 않은 글의 백업과 복원 (FEATURES.md F-05, PLAN.md §4.4).
//
// 수정한 문서는 입력이 멈추고 [BackupScheduler.delay] 뒤에 앱 데이터 폴더에 쓴다. 저장하거나 버리면 지운다.
// 앱이 강제로 꺼져도 다음 실행 때 [BackupStore.list] 로 찾아 되살린다. 이름 없는 새 문서도 같다.
//
// 한 문서는 파일 두 개다: `<id>.txt` (LF 로 정리된 글, UTF-8) 와 `<id>.json` (원래 경로·형식·디스크 상태).
// 각각 임시 파일에 쓴 뒤 바꿔친다 — 이 폴더는 앱 것이라 권한·링크를 지킬 필요가 없다 (safe_write.dart 와 다름).
// 글 전체는 백업을 쓸 때만 만든다: 입력마다 문자열을 만들지 않는다 (PLAN.md §3.2 P1).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'text_format.dart';

final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _random = Random();

/// 탭마다 하나. 세션(F-04)도 이 값으로 백업을 가리킨다.
String newBackupId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_random.nextInt(1 << 32).toRadixString(36)}';

/// 백업과 함께 두는 정보.
class BackupMeta {
  const BackupMeta({
    this.path,
    this.title,
    required this.format,
    this.diskModified,
    this.diskLength,
    this.readOnly = false,
    this.language,
    this.indent,
  });

  /// 원래 파일. 이름 없는 새 문서면 null.
  final String? path;

  /// 이름 없는 문서의 탭 이름 (예: "새 문서 2").
  final String? title;

  /// 복원한 뒤 저장할 때 쓸 형식.
  final TextFormat format;

  /// 문서를 읽거나 마지막으로 저장했을 때의 디스크 상태. 복원할 때 파일이 그 뒤 바뀌었는지 본다.
  final DateTime? diskModified;
  final int? diskLength;
  final bool readOnly;

  /// 사용자가 직접 고른 구문 강조 언어 id. 세션에 없는 백업을 되살릴 때도 언어를 지킨다.
  final String? language;

  /// 사용자가 직접 고른 들여쓰기 (E-05).
  final String? indent;

  Map<String, Object?> toJson(DateTime updatedAt) => {
    'version': 1,
    'path': path,
    'title': title,
    'encoding': format.encoding.name,
    'bom': format.bom,
    'lineEnding': format.lineEnding.name,
    'diskModified': diskModified?.toUtc().toIso8601String(),
    'diskLength': diskLength,
    'readOnly': readOnly,
    if (language != null) 'language': language,
    if (indent != null) 'indent': indent,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  static BackupMeta fromJson(Map<String, dynamic> j) => BackupMeta(
    path: j['path'] as String?,
    title: j['title'] as String?,
    format: TextFormat(
      encoding: TextEncoding.values.byName(j['encoding'] as String),
      bom: j['bom'] as bool? ?? false,
      lineEnding: LineEnding.values.byName(j['lineEnding'] as String),
    ),
    diskModified: j['diskModified'] == null ? null : DateTime.parse(j['diskModified'] as String),
    diskLength: j['diskLength'] as int?,
    readOnly: j['readOnly'] as bool? ?? false,
    language: j['language'] as String?,
    indent: j['indent'] as String?,
  );
}

/// 복원할 때 원래 파일과의 관계.
enum BackupOrigin {
  /// 이름 없는 새 문서.
  untitled,

  /// 원래 파일이 백업을 만들 때 기준과 같다. 그대로 되살리면 된다.
  diskUnchanged,

  /// 원래 파일이 그 뒤 바뀌었다. 사용자에게 어느 쪽을 쓸지 묻는다.
  diskChanged,

  /// 원래 파일이 없어졌다.
  diskMissing,
}

class StoredBackup {
  const StoredBackup(this.id, this.meta, this.updatedAt, this._textPath);

  final String id;
  final BackupMeta meta;
  final DateTime updatedAt;
  final String _textPath;

  Future<String> readText() => File(_textPath).readAsString();

  Future<BackupOrigin> origin() async {
    final path = meta.path;
    if (path == null) return BackupOrigin.untitled;
    final stat = await File(path).stat();
    if (stat.type == FileSystemEntityType.notFound) return BackupOrigin.diskMissing;
    final sameTime = meta.diskModified != null && stat.modified.isAtSameMomentAs(meta.diskModified!);
    return sameTime && stat.size == meta.diskLength ? BackupOrigin.diskUnchanged : BackupOrigin.diskChanged;
  }
}

class BackupStore {
  BackupStore(this.dir);

  final Directory dir;

  String _path(String id, String ext) {
    if (!_idPattern.hasMatch(id)) throw ArgumentError.value(id, 'id', 'letters, digits, - and _ only');
    return '${dir.path}${Platform.pathSeparator}$id.$ext';
  }

  Future<void> write(String id, String text, BackupMeta meta, {DateTime? now}) async {
    await dir.create(recursive: true);
    final Uint8List bytes = text.length > 1024 * 1024
        ? await Isolate.run(() => utf8.encode(text))
        : utf8.encode(text);
    await _replace(_path(id, 'txt'), bytes);
    await _replace(_path(id, 'json'), utf8.encode(jsonEncode(meta.toJson(now ?? DateTime.now()))));
  }

  Future<void> delete(String id) async {
    for (final ext in const ['json', 'txt', 'json.tmp', 'txt.tmp']) {
      try {
        await File(_path(id, ext)).delete();
      } on FileSystemException {
        // 이미 없다.
      }
    }
  }

  /// 남아 있는 백업, 오래된 것부터. 깨진 백업은 건너뛰되 지우지 않는다.
  Future<List<StoredBackup>> list() async {
    if (!await dir.exists()) return const [];
    final out = <StoredBackup>[];
    await for (final entry in dir.list()) {
      final name = entry.uri.pathSegments.last;
      if (entry is! File || !name.endsWith('.json')) continue;
      final id = name.substring(0, name.length - 5);
      if (!_idPattern.hasMatch(id)) continue;
      final textPath = _path(id, 'txt');
      if (!await File(textPath).exists()) continue;
      try {
        final json = jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
        out.add(StoredBackup(id, BackupMeta.fromJson(json), DateTime.parse(json['updatedAt'] as String), textPath));
      } on Object {
        continue;
      }
    }
    out.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return out;
  }

  static Future<void> _replace(String path, List<int> bytes) async {
    final tmp = File('$path.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(path);
  }
}

/// 백업을 쓸 때 부른다. 그 순간의 글과 정보를 돌려준다. 큰 글은 여러 번에 나눠 만들 수 있게 Future 도 된다.
typedef BackupSnapshot = FutureOr<(String text, BackupMeta meta)> Function();

/// 입력이 멈추면 백업을 쓴다. 문서마다 쓰기를 한 줄로 세워, 지우기가 늦게 끝난 쓰기에 덮이지 않게 한다.
class BackupScheduler {
  BackupScheduler(this.store, {this.delay = const Duration(milliseconds: 1500), this.onError});

  final BackupStore store;
  final Duration delay;

  /// 백업 실패는 편집을 막지 않는다. 상태 줄 등에 알리는 데 쓴다.
  final void Function(String id, Object error)? onError;

  final _timers = <String, Timer>{};
  final _snapshots = <String, BackupSnapshot>{};
  final _queues = <String, Future<void>>{};

  /// 글이 바뀔 때마다 부른다. 부를 때마다 기다리는 시간이 다시 시작된다.
  void changed(String id, BackupSnapshot snapshot) {
    _snapshots[id] = snapshot;
    _timers.remove(id)?.cancel();
    _timers[id] = Timer(delay, () => _flush(id));
  }

  /// 저장했거나 바뀐 것을 버렸거나 탭을 닫았다. 예약을 지우고 백업도 지운다.
  Future<void> clean(String id) {
    _timers.remove(id)?.cancel();
    _snapshots.remove(id);
    return _enqueue(id, () => store.delete(id));
  }

  /// 예약된 백업을 지금 모두 쓴다 (앱을 닫기 전).
  Future<void> flushAll() async {
    final ids = [..._timers.keys];
    for (final id in ids) {
      _timers.remove(id)?.cancel();
    }
    await Future.wait([for (final id in ids) _flush(id)]);
    await Future.wait([..._queues.values]);
  }

  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _snapshots.clear();
  }

  Future<void> _flush(String id) {
    _timers.remove(id);
    final snapshot = _snapshots[id];
    if (snapshot == null) return Future.value();
    // 앞선 쓰기가 끝난 뒤에 글을 만든다: 그 사이의 입력까지 담기고, 실패도 onError 로 간다.
    return _enqueue(id, () async {
      if (!identical(_snapshots[id], snapshot)) return; // 그 사이 clean 됐거나 새 예약이 있다.
      final (text, meta) = await snapshot();
      await store.write(id, text, meta);
    });
  }

  Future<void> _enqueue(String id, Future<void> Function() job) {
    final previous = _queues[id] ?? Future.value();
    late final Future<void> next;
    next = previous.then((_) => job()).catchError((Object e) => onError?.call(id, e)).whenComplete(() {
      if (identical(_queues[id], next)) _queues.remove(id);
    });
    _queues[id] = next;
    return next;
  }
}
