// OS 가 보낸 "이 파일을 열어라" 요청 (FEATURES.md O-02, O-03).
//
// - Windows: 첫 실행의 명령줄 인자, 그리고 이미 실행 중일 때 둘째 실행이 러너(windows/runner/single_instance.h)로 넘긴 경로.
// - macOS: Finder 의 "다음으로 열기"·더블 클릭·Dock 아이콘에 놓기 (macos/Runner/AppDelegate.swift). 단일 인스턴스는 OS 가 한다.
// - Linux: 첫 실행의 명령줄 인자, 그리고 이미 실행 중일 때 둘째 실행이 D-Bus 로 넘긴 경로 (linux/runner/my_application.cc,
//   GApplication 단일 인스턴스).
//
// 네이티브 쪽은 Dart 가 'ready' 를 보낼 때까지 요청을 쌓아 두었다가 'open' 으로 넘긴다. 이쪽도 화면이 붙기 전에 온 요청은
// 쌓아 두었다가 [attach] 할 때 넘긴다 — Finder 에서 파일을 열어 앱이 켜지면 요청이 화면보다 먼저 온다.

import 'package:flutter/services.dart';

class OpenRequests {
  OpenRequests({MethodChannel? channel}) : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'art.zoomon.daylightnotebook/open';

  final MethodChannel _channel;
  final List<String> _pending = [];
  void Function(List<String> paths)? _handler;

  /// 네이티브 쪽 요청을 받기 시작한다. [launchArgs] 는 main 의 인자 (Windows·Linux 의 첫 실행).
  Future<void> start(List<String> launchArgs) async {
    _deliver(pathsFromArgs(launchArgs));
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is List) {
        _deliver([for (final p in call.arguments as List) if (p is String && p.isNotEmpty) p]);
      }
    });
    try {
      await _channel.invokeMethod<void>('ready');
    } on MissingPluginException {
      // 네이티브 쪽이 없는 경우(시험): 명령줄 인자만 쓴다.
    } on PlatformException {
      // 마찬가지.
    }
  }

  /// 화면이 요청을 받기 시작한다. 그 전에 온 요청을 바로 넘긴다.
  void attach(void Function(List<String> paths) handler) {
    _handler = handler;
    if (_pending.isNotEmpty) {
      final paths = [..._pending];
      _pending.clear();
      handler(paths);
    }
  }

  void detach() => _handler = null;

  void _deliver(List<String> paths) {
    if (paths.isEmpty) return;
    final handler = _handler;
    if (handler == null) {
      _pending.addAll(paths);
    } else {
      handler(paths);
    }
  }

  /// 명령줄 인자 가운데 파일 경로. `-` 로 시작하는 선택지(flutter run 이 붙이는 것 등)는 뺀다.
  /// `파일:줄:열` 형식(O-04)은 그대로 넘기고 화면이 [OpenTarget.parse] 로 푼다.
  static List<String> pathsFromArgs(List<String> args) => [
    for (final a in args)
      if (a.isNotEmpty && !a.startsWith('-')) a,
  ];
}
