// 파일 위치 열기·터미널 열기 (FEATURES.md O-06). 어떤 프로그램을 어떤 인자로 띄울지만 정한다 (Flutter 의존 없음, 시험 가능).
// 띄우기는 [launchFirst]: 앞의 것부터 해 보고 프로그램이 없으면 다음 것.

import 'dart:io';

enum HostOs {
  macos,
  windows,
  linux;

  static HostOs get current => Platform.isMacOS
      ? macos
      : Platform.isWindows
      ? windows
      : linux;
}

/// 띄울 프로그램 하나.
class LaunchSpec {
  const LaunchSpec(this.executable, [this.arguments = const [], this.workingDirectory]);

  final String executable;
  final List<String> arguments;
  final String? workingDirectory;

  @override
  String toString() => [executable, ...arguments, if (workingDirectory != null) '(in $workingDirectory)'].join(' ');
}

/// 파일 관리자에서 [path] 를 골라 보인다. Linux 는 고르는 표준이 없어 폴더만 연다.
List<LaunchSpec> revealSpecs(String path, HostOs os) => switch (os) {
  HostOs.macos => [
    LaunchSpec('open', ['-R', path]),
  ],
  // explorer 는 "/select,경로" 를 한 인자로 받는다.
  HostOs.windows => [
    LaunchSpec('explorer.exe', ['/select,$path']),
  ],
  HostOs.linux => [
    LaunchSpec('xdg-open', [File(path).parent.path]),
  ],
};

/// [dir] 에서 터미널을 연다. 있는 것 중 앞의 것.
List<LaunchSpec> terminalSpecs(String dir, HostOs os) => switch (os) {
  HostOs.macos => [
    LaunchSpec('open', ['-a', 'Terminal', dir]),
  ],
  HostOs.windows => [
    LaunchSpec('wt.exe', ['-d', dir]),
    LaunchSpec('cmd.exe', ['/c', 'start', '', 'cmd.exe', '/K'], dir),
  ],
  HostOs.linux => [
    LaunchSpec('x-terminal-emulator', const [], dir),
    LaunchSpec('gnome-terminal', ['--working-directory=$dir']),
    LaunchSpec('konsole', ['--workdir', dir]),
    LaunchSpec('xfce4-terminal', ['--working-directory=$dir']),
    LaunchSpec('xterm', const [], dir),
  ],
};

/// 띄우는 방법. 시험은 가짜로 바꾼다.
typedef Launcher = Future<bool> Function(List<LaunchSpec> candidates);

/// 앞의 것부터 띄워 본다. 하나라도 떴으면 true. 프로그램이 없으면(ProcessException) 다음 것.
Future<bool> launchFirst(List<LaunchSpec> candidates) async {
  for (final c in candidates) {
    try {
      await Process.start(
        c.executable,
        c.arguments,
        workingDirectory: c.workingDirectory,
        mode: ProcessStartMode.detached,
      );
      return true;
    } on ProcessException {
      continue;
    }
  }
  return false;
}
