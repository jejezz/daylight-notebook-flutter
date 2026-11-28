// 최근 파일 목록 (FEATURES.md F-07). 시작 화면에 보이고, 항목마다 X 로 목록에서만 뺀다 (파일은 건드리지 않는다).

import 'dart:io';

import 'package:flutter/foundation.dart';

import 'json_file.dart';

class RecentFiles extends ChangeNotifier {
  RecentFiles(this.file, {this.limit = 20});

  final File file;
  final int limit;
  final _writer = SerialWriter();
  List<String> _paths = const [];

  /// 최근에 연 것부터.
  List<String> get paths => _paths;

  Future<void> load() async {
    final json = await readJsonFile(file);
    if (json is Map && json['paths'] is List) {
      _paths = [
        for (final p in json['paths'] as List)
          if (p is String && p.isNotEmpty) p,
      ].take(limit).toList(growable: false);
      notifyListeners();
    }
  }

  /// 열었거나 저장했다. 맨 앞으로 옮긴다.
  Future<void> add(String path) => _set([path, ..._paths.where((p) => !_same(p, path))]);

  /// 목록에서만 뺀다.
  Future<void> remove(String path) => _set([..._paths.where((p) => !_same(p, path))]);

  Future<void> clear() => _set(const []);

  Future<void> _set(List<String> next) {
    _paths = next.take(limit).toList(growable: false);
    notifyListeners();
    final snapshot = _paths;
    return _writer.run(() => writeJsonFile(file, {'version': 1, 'paths': snapshot}));
  }

  /// Windows·macOS 는 대소문자를 가리지 않는 파일 시스템이 기본이다.
  static bool _same(String a, String b) =>
      Platform.isLinux ? a == b : a.toLowerCase() == b.toLowerCase();
}
