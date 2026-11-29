// 비교 탭의 내용 (FEATURES.md W-07): 두 쪽의 이름·경로·글. 연 순간의 글을 비교하고, "다시 비교"를 누르면 다시 가져온다
// — 열린 탭이면 지금 글(저장하지 않은 고침 포함), 아니면 디스크. 고칠 때마다 다시 비교하지 않는다 (큰 파일에서 무겁다).

import 'package:flutter/foundation.dart';

class CompareSide {
  const CompareSide({required this.title, required this.text, this.path, this.documentId});

  /// 탭 이름 또는 파일 이름. "(저장된 것)" 처럼 덧붙인 이름일 수 있다.
  final String title;
  final String text;
  final String? path;

  /// 열린 탭에서 가져왔으면 그 탭의 id (다시 비교할 때 같은 탭을 찾는다).
  final String? documentId;
}

class CompareData extends ChangeNotifier {
  CompareData(this._left, this._right, {this.reload});

  CompareSide _left;
  CompareSide _right;
  bool _ignoreWhitespace = false;

  /// 두 쪽을 다시 가져온다 (화면이 채운다). 없으면 다시 비교할 수 없다.
  final Future<(CompareSide, CompareSide)> Function(CompareSide left, CompareSide right)? reload;

  CompareSide get left => _left;
  CompareSide get right => _right;
  bool get ignoreWhitespace => _ignoreWhitespace;

  String get title => '${_left.title} ↔ ${_right.title}';

  void swap() {
    final left = _left;
    _left = _right;
    _right = left;
    notifyListeners();
  }

  set ignoreWhitespace(bool on) {
    if (on == _ignoreWhitespace) return;
    _ignoreWhitespace = on;
    notifyListeners();
  }

  Future<void> refresh() async {
    final r = reload;
    if (r == null) return;
    final (left, right) = await r(_left, _right);
    _left = left;
    _right = right;
    notifyListeners();
  }
}
