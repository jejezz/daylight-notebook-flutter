// Editor performance probe: one scenario per process, results written as JSON.
//
//   flutter build windows --release -t tool/spikes/perf/perf_main.dart
//   pwsh tool/spikes/perf/run.ps1
//
// Arguments: --out=<json> --size=<MB> --shape=code|longline --mode=full|plain
//   --wrap=1       word wrap on (off by default here)
//   --maxline=<n>  maxLengthSingleLineRendering
//   full  = syntax highlighting and fold analysis on (the editor's defaults)
//   plain = both off (what a "large file" tier would do)
//
// Numbers are for this widget (re_editor fork) alone; document loading,
// tabs and the status bar of the real app are not part of it.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/styles/atom-one-light.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = {
    for (final a in args)
      if (a.startsWith('--') && a.contains('='))
        a.substring(2, a.indexOf('=')): a.substring(a.indexOf('=') + 1),
  };
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
      const WindowOptions(size: Size(1200, 720), title: 'perf probe'), () async {});
  final host = GlobalKey<_HostState>();
  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: _Host(key: host)));
  await SchedulerBinding.instance.endOfFrame;
  await windowManager.show();
  await windowManager.focus();
  try {
    await _Probe(host.currentState!, options).run();
  } catch (e, s) {
    stderr.writeln('$e\n$s');
    final out = options['out'];
    if (out != null) File('$out.error').writeAsStringSync('$e\n$s');
    exit(1);
  }
  exit(0);
}

class _Host extends StatefulWidget {
  const _Host({super.key});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Widget? _child;

  void show(Widget? child) => setState(() => _child = child);

  @override
  Widget build(BuildContext context) => Scaffold(body: _child ?? const SizedBox.expand());
}

/// Longest time the UI isolate could not run a timer — a direct view of jank.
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

  /// Largest gap (ms) since the previous call.
  double take() {
    _tick();
    final value = _max / 1000;
    _max = 0;
    return value;
  }

  void dispose() => _timer.cancel();
}

class _Probe {
  _Probe(this.host, this.options);

  final _HostState host;
  final Map<String, String> options;
  final result = <String, Object?>{};

  void _record(String key, Object? value) {
    result[key] = value;
    File(options['out']!).writeAsStringSync(jsonEncode(result));
  }

  static double _ms(Stopwatch w) => double.parse((w.elapsedMicroseconds / 1000).toStringAsFixed(2));

  static double _round(double v) => double.parse(v.toStringAsFixed(2));

  static Map<String, double> _stats(List<double> values) {
    final sorted = [...values]..sort();
    double at(double p) => sorted[min(sorted.length - 1, (sorted.length * p).floor())];
    return {'p50': _round(at(0.5)), 'p95': _round(at(0.95)), 'max': _round(sorted.last)};
  }

  static int _rssMb() => ProcessInfo.currentRss ~/ (1024 * 1024);

  Future<void> run() async {
    final sizeMb = int.parse(options['size'] ?? '1');
    final shape = options['shape'] ?? 'code';
    final full = (options['mode'] ?? 'full') == 'full';
    _record('size_mb', sizeMb);
    _record('shape', shape);
    _record('mode', full ? 'full' : 'plain');
    final wrap = options['wrap'] == '1';
    final maxLine = int.tryParse(options['maxline'] ?? '');
    _record('wrap', wrap);
    _record('max_line_rendering', maxLine);

    final file = await _testFile(sizeMb, shape);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    _record('rss_empty_mb', _rssMb());

    final stall = _StallMonitor();
    var watch = Stopwatch()..start();
    final bytes = await file.readAsBytes();
    _record('read_ms', _ms(watch));
    watch = Stopwatch()..start();
    final text = utf8.decode(bytes);
    _record('decode_ms', _ms(watch));
    watch = Stopwatch()..start();
    final controller = CodeLineEditingController.fromText(text);
    _record('controller_ms', _ms(watch));
    _record('lines', controller.codeLines.length);

    final find = CodeFindController(controller);
    final focus = FocusNode();
    watch = Stopwatch()..start();
    host.show(CodeEditor(
      controller: controller,
      findController: find,
      focusNode: focus,
      autofocus: true,
      wordWrap: wrap,
      maxLengthSingleLineRendering: maxLine,
      chunkAnalyzer: full ? const DefaultCodeChunkAnalyzer() : const NonCodeChunkAnalyzer(),
      indicatorBuilder: (context, editing, chunk, notifier) => Row(children: [
        DefaultCodeLineNumber(controller: editing, notifier: notifier),
        DefaultCodeChunkIndicator(width: 20, controller: chunk, notifier: notifier),
      ]),
      style: CodeEditorStyle(
        fontSize: 13,
        fontFamily: 'Consolas',
        codeTheme: full
            ? CodeHighlightTheme(
                languages: {'dart': CodeHighlightThemeMode(mode: langDart)},
                theme: atomOneLightTheme)
            : null,
      ),
    ));
    await SchedulerBinding.instance.endOfFrame;
    _record('first_frame_ms', _ms(watch));
    stall.take();
    await Future<void>.delayed(const Duration(seconds: 3));
    _record('open_stall_ms', _round(stall.take()));
    _record('rss_open_mb', _rssMb());

    final middle = controller.codeLines.length ~/ 2;
    controller.selection = CodeLineSelection.collapsed(index: middle, offset: 0);
    controller.makeCursorCenterIfInvisible();
    await SchedulerBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 800));

    Future<void> repeat(String name, int count, void Function() action) async {
      final sync = <double>[], frame = <double>[], stalls = <double>[];
      for (var i = 0; i < count; i++) {
        stall.take();
        final w = Stopwatch()..start();
        action();
        sync.add(_ms(w));
        await SchedulerBinding.instance.endOfFrame;
        frame.add(_ms(w));
        // Leave room for the highlight / fold results to come back.
        await Future<void>.delayed(const Duration(milliseconds: 350));
        stalls.add(stall.take());
        _record(name, {'n': i + 1, 'sync_ms': _stats(sync), 'frame_ms': _stats(frame), 'stall_ms': _stats(stalls)});
      }
    }

    await repeat('type', 20, () => controller.replaceSelection('x'));
    await repeat('cursor', 20, () => controller.moveCursor(AxisDirection.down));
    _record('rss_edited_mb', _rssMb());

    // What a "modified?" check by string comparison costs (Taskbench's way).
    final saved = controller.text;
    final dirty = <double>[];
    for (var i = 0; i < 5; i++) {
      final w = Stopwatch()..start();
      final changed = controller.text != saved;
      dirty.add(_ms(w));
      if (changed) throw StateError('unexpected');
    }
    _record('dirty_by_text_ms', _stats(dirty));
    // And by comparing the line structure instead.
    final savedLines = controller.codeLines;
    controller.replaceSelection('y');
    await SchedulerBinding.instance.endOfFrame;
    watch = Stopwatch()..start();
    final differs = !controller.codeLines.equals(savedLines);
    _record('dirty_by_lines_ms', _ms(watch));
    if (!differs) throw StateError('edit not detected');

    watch = Stopwatch()..start();
    controller.selection = CodeLineSelection.collapsed(index: controller.codeLines.length - 1, offset: 0);
    controller.makeCursorCenterIfInvisible();
    await SchedulerBinding.instance.endOfFrame;
    _record('jump_to_end_ms', _ms(watch));
    await Future<void>.delayed(const Duration(milliseconds: 800));
    controller.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    await Future<void>.delayed(const Duration(milliseconds: 500));

    Future<void> search(String name, String pattern) async {
      _record(name, 'running');
      final done = Completer<int>();
      void listener() {
        final value = find.value;
        if (value != null && !value.searching && value.result != null &&
            value.result!.option.pattern == pattern && !done.isCompleted) {
          done.complete(value.result!.matches.length);
        }
      }

      find.addListener(listener);
      stall.take();
      final w = Stopwatch()..start();
      find.findMode();
      find.findInputController.text = pattern;
      try {
        final matches = await done.future.timeout(const Duration(seconds: 60));
        _record(name, {'ms': _ms(w), 'matches': matches, 'stall_ms': _round(stall.take())});
      } on TimeoutException {
        _record(name, {'ms': '>60000', 'stall_ms': _round(stall.take())});
      }
      find.removeListener(listener);
    }

    if (shape == 'code') {
      await search('find_rare', 'needle');
      await search('find_common', 'value');
    }
    _record('rss_end_mb', _rssMb());
    _record('done', true);
    stall.dispose();
  }

  /// A deterministic Dart-like file (or one very long line) of about [sizeMb] MB.
  Future<File> _testFile(int sizeMb, String shape) async {
    final dir = Directory('${Directory.systemTemp.path}${Platform.pathSeparator}daylight_notebook_perf')
      ..createSync(recursive: true);
    final file = File('${dir.path}${Platform.pathSeparator}${shape}_${sizeMb}mb.dart');
    final target = sizeMb * 1024 * 1024;
    if (file.existsSync() && file.lengthSync() >= target) return file;
    final buffer = StringBuffer();
    var bytes = 0;
    var i = 0;
    void add(String s, [int extra = 0]) {
      buffer.write(s);
      bytes += s.length + extra;
    }

    if (shape == 'longline') {
      add('[');
      while (bytes < target) {
        add('{"id":$i,"name":"item $i","tags":["a","b"]},');
        i++;
      }
      add('{}]');
    } else {
      // About one "needle" per tenth of the file.
      final needleEvery = max(1, target ~/ 330 ~/ 10);
      while (bytes < target) {
        add('class Item$i {\n');
        add('  final int value = $i; // a trailing comment to give the line a usual width\n');
        add('  // 한글 주석도 섞는다: 항목 $i\n', 26);
        add('  String describe(List<String> names) {\n');
        add("    final label = names.isEmpty ? 'none' : names.join(', ');\n");
        if (i % needleEvery == 0) add('    // needle\n');
        add("    return 'Item \$value of \$label and some more text';\n");
        add('  }\n');
        add('}\n\n');
        i++;
      }
    }
    await file.writeAsString(buffer.toString(), flush: true);
    return file;
  }
}
