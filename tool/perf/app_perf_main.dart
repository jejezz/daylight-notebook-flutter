// 앱 전체 성능 측정 (PLAN.md §2, M1 4단계). tool/spikes/perf/perf_main.dart 를 바탕으로 했다.
// 달라진 곳: 편집기 위젯 하나가 아니라 실제 화면(WorkspaceScreen)·문서 계층(readDocument)·세션·백업·상태 줄을 함께 띄운다.
//
//   flutter build macos --release -t tool/perf/app_perf_main.dart
//   DN_PERF="size=10 out=/tmp/perf_10.json" "build/macos/Build/Products/Release/Daylight Notebook.app/Contents/MacOS/Daylight Notebook"
//
// 옵션(DN_PERF, 공백으로 나눔): size=<MB> out=<json>.
// restore=<none|typical|heavy> 를 주면 그 대신 시작 때 세션 복원이 더하는 시간을 잰다 ([_measureRestore]).
// open=<기록 파일> 을 주면 실행 중 파일 열기 요청(Finder·`open -a`)을 받아 표시한 시각을 적는다 ([_serveOpenRequests],
// tool/perf/open_request_macos.sh 가 쓴다). 측정 파일은 시스템 임시 폴더에 만든다(perf_main 과 같은 모양의 Dart 글).
// 앱 데이터(세션·백업)도 임시 폴더를 쓰므로 실제 사용자 데이터는 건드리지 않는다.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/platform/open_requests.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = {
    for (final a in (Platform.environment['DN_PERF'] ?? '').split(' '))
      if (a.contains('=')) a.substring(0, a.indexOf('=')): a.substring(a.indexOf('=') + 1),
  };
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(size: Size(1200, 720), title: 'Daylight Notebook perf'),
    () async {},
  );
  // 실제 앱과 같은 식별자로 실행되므로 설정을 메모리에만 둔다: 사용자의 편집기 설정을 건드리지 않는다.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final settings = await EditorSettings.load();
  if (options['open'] case final log?) {
    await _serveOpenRequests(settings, log);
    return;
  }
  if (options['restore'] case final scenario?) {
    await _measureRestore(scenario, settings, options['out']);
    exit(0);
  }
  final root = Directory.systemTemp.createTempSync('dn_app_perf_');
  final workspace = Workspace(copies: SaveCopies(Directory('${root.path}/copies')));
  final keeper = SessionKeeper(
    workspace: workspace,
    sessions: SessionStore(File('${root.path}/session.json')),
    backups: BackupStore(Directory('${root.path}/backups')),
  );
  await keeper.restore();
  runApp(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(dense: true),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: workspace, onAbout: () {}),
      ),
    ),
  );
  await SchedulerBinding.instance.endOfFrame;
  await windowManager.show();
  await windowManager.focus();
  try {
    await _Probe(workspace, options).run();
  } catch (e, s) {
    stderr.writeln('$e\n$s');
    final out = options['out'];
    if (out != null) File('$out.error').writeAsStringSync('$e\n$s');
    exit(1);
  }
  keeper.dispose();
  root.deleteSync(recursive: true);
  exit(0);
}

/// 시작 때 세션 복원(F-04·F-05)이 첫 화면까지 더하는 시간. 앞 실행을 흉내 내 세션·백업을 만든 뒤
/// 새 작업 공간으로 [SessionKeeper.restore] → 첫 프레임(지금 탭의 편집기 포함)까지 잰다.
///
/// - none: 세션 없음 (기준).
/// - typical: 저장된 파일 8개(20–200 KB) + 저장 안 한 글 2개(50 KB). 지금 탭은 가운데 파일.
/// - heavy: typical + 10 MB 파일(지금 탭) + 저장 안 한 1 MB.
Future<void> _measureRestore(String scenario, EditorSettings settings, String? out) async {
  final root = Directory.systemTemp.createTempSync('dn_restore_perf_');
  final files = Directory('${root.path}/files')..createSync();
  SessionKeeper keeperAt(Workspace ws) => SessionKeeper(
    workspace: ws,
    sessions: SessionStore(File('${root.path}/session.json')),
    backups: BackupStore(Directory('${root.path}/backups')),
  );
  String text(int bytes, String tag) {
    final line = '  final value = "$tag"; // 한글 주석도 섞는다 — 줄 하나의 보통 너비\n';
    return line * (bytes ~/ line.length + 1);
  }

  // 앞 실행.
  if (scenario != 'none') {
    final before = Workspace(copies: SaveCopies(Directory('${root.path}/copies')));
    final keeper = keeperAt(before);
    await keeper.restore();
    for (var i = 0; i < 8; i++) {
      final f = File('${files.path}/file_$i.dart')..writeAsStringSync(text(20 * 1024 + i * 25 * 1024, 'f$i'));
      await before.open(f.path);
    }
    for (var i = 0; i < 2; i++) {
      before.newFile().controller.text = text(50 * 1024, 'u$i');
    }
    if (scenario == 'heavy') {
      before.newFile().controller.text = text(1024 * 1024, 'big unsaved');
      final big = File('${files.path}/big.dart')..writeAsStringSync(text(10 * 1024 * 1024, 'big'));
      await before.open(big.path);
    } else {
      before.activate(4);
    }
    await keeper.flush();
    keeper.dispose();
    before.dispose();
  }

  // 이번 실행.
  final workspace = Workspace(copies: SaveCopies(Directory('${root.path}/copies')));
  final keeper = keeperAt(workspace);
  final watch = Stopwatch()..start();
  final report = await keeper.restore();
  final restoreMs = watch.elapsedMicroseconds / 1000;
  runApp(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(dense: true),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: workspace, onAbout: () {}),
      ),
    ),
  );
  await SchedulerBinding.instance.endOfFrame;
  final firstFrameMs = watch.elapsedMicroseconds / 1000;
  await windowManager.show();
  final result = {
    'scenario': scenario,
    'tabs': report.tabs,
    'unsaved': report.unsaved,
    'restore_ms': _Probe._round(restoreMs),
    'restore_to_first_frame_ms': _Probe._round(firstFrameMs),
  };
  stdout.writeln(jsonEncode(result));
  if (out != null) File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(result));
  await Future<void>.delayed(const Duration(milliseconds: 500));
  keeper.dispose();
  root.deleteSync(recursive: true);
}

/// 실제 앱처럼 OS 의 파일 열기 요청을 받는다 (main.dart 와 같은 OpenRequests·창 앞으로 가져오기). 문서가 열리고 그 첫 프레임이
/// 그려지면 `<epoch µs> <경로>` 한 줄을 [log] 에 붙인다. 끝내지 않는다 — 재는 쪽이 앱을 닫는다.
Future<void> _serveOpenRequests(EditorSettings settings, String log) async {
  final root = Directory.systemTemp.createTempSync('dn_open_perf_');
  final workspace = Workspace(copies: SaveCopies(Directory('${root.path}/copies')));
  final requests = OpenRequests();
  unawaited(requests.start(const []));
  var seen = 0;
  workspace.addListener(() {
    final docs = workspace.documents;
    if (docs.length <= seen) {
      seen = docs.length;
      return;
    }
    seen = docs.length;
    final path = docs.last.path;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      File(log)
          .writeAsStringSync('${DateTime.now().microsecondsSinceEpoch} $path\n', mode: FileMode.append, flush: true);
    });
    SchedulerBinding.instance.scheduleFrame();
  });
  runApp(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(dense: true),
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(
          workspace: workspace,
          onAbout: () {},
          openRequests: requests,
          bringToFront: () async {
            await windowManager.show();
            await windowManager.focus();
          },
        ),
      ),
    ),
  );
  await SchedulerBinding.instance.endOfFrame;
  await windowManager.show();
  File(log).writeAsStringSync('${DateTime.now().microsecondsSinceEpoch} ready\n', mode: FileMode.append, flush: true);
}

/// UI isolate 가 타이머를 돌리지 못한 가장 긴 시간 — 화면이 멈춘 시간.
class _StallMonitor {
  final _watch = Stopwatch()..start();
  late final Timer _timer;
  int _last = 0;
  int _max = 0;

  _StallMonitor() {
    _timer = Timer.periodic(const Duration(milliseconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = _watch.elapsedMicroseconds;
    _max = max(_max, now - _last);
    _last = now;
  }

  double take() {
    _tick();
    final value = _max / 1000;
    _max = 0;
    return value;
  }

  void dispose() => _timer.cancel();
}

class _Probe {
  _Probe(this.workspace, this.options);

  final Workspace workspace;
  final Map<String, String> options;
  final result = <String, Object?>{};

  void _record(String key, Object? value) {
    result[key] = value;
    final out = options['out'];
    if (out != null) File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(result));
  }

  static double _ms(Stopwatch w) => _round(w.elapsedMicroseconds / 1000);
  static double _round(double v) => double.parse(v.toStringAsFixed(2));

  static Map<String, double> _stats(List<double> values) {
    final sorted = [...values]..sort();
    double at(double p) => sorted[min(sorted.length - 1, (sorted.length * p).floor())];
    return {'p50': _round(at(0.5)), 'p95': _round(at(0.95)), 'max': _round(sorted.last)};
  }

  Future<void> run() async {
    final sizeMb = int.parse(options['size'] ?? '1');
    _record('size_mb', sizeMb);
    final file = await _testFile(sizeMb);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    _record('rss_empty_mb', ProcessInfo.currentRss ~/ (1024 * 1024));

    final stall = _StallMonitor();
    stall.take();
    var watch = Stopwatch()..start();
    final doc = await workspace.open(file.path);
    _record('open_call_ms', _ms(watch));
    await SchedulerBinding.instance.endOfFrame;
    _record('open_first_frame_ms', _ms(watch));
    _record('open_stall_ms', _round(stall.take()));
    _record('lines', doc.controller.codeLines.length);
    await Future<void>.delayed(const Duration(seconds: 3));
    _record('after_open_stall_ms', _round(stall.take()));
    _record('rss_open_mb', ProcessInfo.currentRss ~/ (1024 * 1024));

    final controller = doc.controller;
    final middle = controller.codeLines.length ~/ 2;
    controller.selection = CodeLineSelection.collapsed(index: middle, offset: 0);
    controller.makeCursorCenterIfInvisible();
    await SchedulerBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 800));
    stall.take();

    Future<void> repeat(
      String name,
      int count,
      void Function() action, {
      Duration gap = const Duration(milliseconds: 120),
    }) async {
      final sync = <double>[], frame = <double>[], stalls = <double>[];
      for (var i = 0; i < count; i++) {
        stall.take();
        final w = Stopwatch()..start();
        action();
        sync.add(_ms(w));
        await SchedulerBinding.instance.endOfFrame;
        frame.add(_ms(w));
        // 입력 사이 간격. 백업 대기(1.5초)보다 짧아 백업은 이 사이에 쓰이지 않는다.
        await Future<void>.delayed(gap);
        stalls.add(stall.take());
      }
      _record(name, {'n': count, 'sync_ms': _stats(sync), 'frame_ms': _stats(frame), 'stall_ms': _stats(stalls)});
    }

    _record('type_start_us', developer.Timeline.now);
    await repeat('type', 30, () => controller.replaceSelection('x'));
    _record('type_end_us', developer.Timeline.now);
    // 입력을 멈추면 1.5초 뒤 백업을 쓴다: 그때 글 전체를 만든다.
    stall.take();
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    _record('backup_idle_stall_ms', _round(stall.take()));
    await repeat('cursor', 30, () => controller.moveCursor(AxisDirection.down));
    _record('rss_edited_mb', ProcessInfo.currentRss ~/ (1024 * 1024));

    // 찾기 (흔한 말). 결과 위치 계산은 P4 에서 고쳤다.
    final find = doc.find;
    final done = Completer<int>();
    void listener() {
      final v = find.value;
      if (v != null && !v.searching && v.result?.option.pattern == 'value' && !done.isCompleted) {
        done.complete(v.result!.matches.length);
      }
    }

    find.addListener(listener);
    stall.take();
    watch = Stopwatch()..start();
    find.findMode();
    find.findInputController.text = 'value';
    try {
      final n = await done.future.timeout(const Duration(seconds: 60));
      _record('find_common', {'ms': _ms(watch), 'matches': n, 'stall_ms': _round(stall.take())});
    } on TimeoutException {
      _record('find_common', {'ms': '>60000'});
    }
    find.removeListener(listener);
    _record('rss_end_mb', ProcessInfo.currentRss ~/ (1024 * 1024));
    _record('done', true);
    stall.dispose();
    // hold=<초>: 끝난 뒤 그만큼 살아 있어 VM service 로 CPU 표본을 가져갈 수 있다 (profile 빌드).
    final hold = int.tryParse(options['hold'] ?? '');
    if (hold != null) await Future<void>.delayed(Duration(seconds: hold));
  }

  /// perf_main.dart 와 같은 모양의 Dart 글 (한글 주석 섞음).
  Future<File> _testFile(int sizeMb) async {
    final dir = Directory('${Directory.systemTemp.path}/daylight_notebook_perf')..createSync(recursive: true);
    final file = File('${dir.path}/app_code_${sizeMb}mb.dart');
    final target = sizeMb * 1024 * 1024;
    if (file.existsSync() && file.lengthSync() >= target) return file;
    final buffer = StringBuffer();
    var bytes = 0, i = 0;
    void add(String s, [int extra = 0]) {
      buffer.write(s);
      bytes += s.length + extra;
    }

    while (bytes < target) {
      add('class Item$i {\n');
      add('  final int value = $i; // a trailing comment to give the line a usual width\n');
      add('  // 한글 주석도 섞는다: 항목 $i\n', 26);
      add('  String describe(List<String> names) {\n');
      add("    final label = names.isEmpty ? 'none' : names.join(', ');\n");
      add("    return 'Item \$value of \$label and some more text';\n");
      add('  }\n');
      add('}\n\n');
      i++;
    }
    await file.writeAsString(buffer.toString(), flush: true);
    return file;
  }
}
