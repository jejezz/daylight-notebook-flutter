// 전체 화면 (FEATURES.md V-13). 창을 바꾸는 일을 화면과 떼어 둔다 — 시험은 가짜로 채운다.

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

/// 창이 전체 화면인지와 바꾸기.
class FullScreenController extends ValueNotifier<bool> {
  FullScreenController(this._apply) : super(false);

  final Future<void> Function(bool on) _apply;

  Future<void> toggle() => set(!value);

  Future<void> set(bool on) async {
    // 화면을 먼저 바꾼다: 창이 바뀌는 동안 앱 바가 잠깐 남지 않게.
    value = on;
    await _apply(on);
  }
}

/// 데스크톱 창. OS 쪽에서 드나든 것(macOS 의 초록 단추·메뉴)도 따라간다.
class WindowFullScreen extends FullScreenController with WindowListener {
  WindowFullScreen() : super(windowManager.setFullScreen) {
    windowManager.addListener(this);
  }

  @override
  void onWindowEnterFullScreen() => value = true;

  @override
  void onWindowLeaveFullScreen() => value = false;

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }
}
