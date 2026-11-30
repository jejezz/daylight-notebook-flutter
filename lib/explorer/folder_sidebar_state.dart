// 폴더 사이드바의 상태 (FEATURES.md F-09): 연 폴더, 보이는지, 폭, 다시 읽기. 작업 공간이 쥐고 세션에 남긴다.

import 'package:flutter/foundation.dart';

class FolderSidebarState extends ChangeNotifier {
  static const minWidth = 160.0;
  static const maxWidth = 600.0;
  static const defaultWidth = 240.0;

  String? _folder;
  bool _visible = false;
  double _width = defaultWidth;
  int _revision = 0;

  /// 연 폴더. 없으면 사이드바가 폴더를 고르라고 한다.
  String? get folder => _folder;
  bool get visible => _visible;
  double get width => _width;

  /// 올라가면 펼친 폴더를 다시 읽는다 (창에 돌아올 때, 저장한 뒤).
  int get revision => _revision;

  /// [path] 를 열고 사이드바를 보인다.
  void open(String path) {
    _folder = path;
    _visible = true;
    notifyListeners();
  }

  void setVisible(bool value) {
    if (value == _visible) return;
    _visible = value;
    notifyListeners();
  }

  void toggle() => setVisible(!_visible);

  void setWidth(double value) {
    final next = value.clamp(minWidth, maxWidth);
    if (next == _width) return;
    _width = next;
    notifyListeners();
  }

  void refresh() {
    _revision++;
    notifyListeners();
  }

  /// 세션에서 되살린다.
  void restore({String? folder, bool visible = false, double? width}) {
    _folder = folder;
    _visible = visible && folder != null;
    _width = (width ?? defaultWidth).clamp(minWidth, maxWidth);
    notifyListeners();
  }
}
