// Manual Korean IME check on a real machine (docs/spikes/ime.md):
//   flutter run -d windows -t tool/spikes/ime/ime_main.dart
//
// An editor with sample lines and a panel showing what the controller holds,
// so a wrong composition is visible even when the painting looks right.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
      const WindowOptions(size: Size(1000, 700), title: 'Korean IME check'), () async {});
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _ImeCheck()));
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await windowManager.show();
    await windowManager.focus();
  });
}

class _ImeCheck extends StatefulWidget {
  const _ImeCheck();

  @override
  State<_ImeCheck> createState() => _ImeCheckState();
}

class _ImeCheckState extends State<_ImeCheck> {
  final controller = CodeLineEditingController.fromText(
    '1. 여기에 한글을 입력: \n'
    '2. abc 가운데 abc 에 입력\n'
    '3. (괄호) "따옴표" 안에 입력: () ""\n'
    '4. 블록 선택용 줄 aaaa\n'
    '5. 블록 선택용 줄 bbbb\n'
    '6. 블록 선택용 줄 cccc\n'
    '\n',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: CodeEditor(
            controller: controller,
            autofocus: true,
            wordWrap: false,
            indicatorBuilder: (context, editing, chunk, notifier) =>
                DefaultCodeLineNumber(controller: editing, notifier: notifier),
            style: CodeEditorStyle(
              fontSize: 16,
              fontFamily: Platform.isMacOS ? 'Menlo' : 'Consolas',
              fontFamilyFallback: const ['Apple SD Gothic Neo', 'Malgun Gothic', 'Noto Sans CJK KR'],
            ),
          ),
        ),
        const Divider(height: 1),
        SizedBox(
          height: 110,
          width: double.infinity,
          child: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) {
              final selection = value.selection;
              final line = value.codeLines[selection.extentIndex].text;
              return Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  'line ${selection.extentIndex + 1}, offset ${selection.extentOffset}, '
                  'composing ${value.composing.start}..${value.composing.end}\n'
                  'text: "$line"\n'
                  'code units: ${line.codeUnits.map((u) => u.toRadixString(16)).join(' ')}',
                  maxLines: 4,
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
