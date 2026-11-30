// 줄 번호로 이동 (FEATURES.md S-05). Ctrl+G (macOS 도 Ctrl+G — ⌘G 는 macOS 에서 "다음 찾기"다), 상태 줄의 위치를 눌러도 된다.
// `12` 는 12번째 줄 처음, `12:5` 는 12번째 줄 5번째 글자 앞. 범위 밖 열은 줄 끝으로 맞춘다.
// 줄 번호는 실제 줄이다: 접힌 구간 안이면 그 구간을 펴고 간다 (folding.dart).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../l10n/app_localizations.dart';
import 'folding.dart';

/// 0부터 센 (줄, 열). 형식이 틀렸거나 줄이 범위 밖이면 null.
({int line, int column})? parseGoTo(String input, int lineCount) {
  final m = RegExp(r'^\s*(\d+)\s*(?:[:,]\s*(\d+)\s*)?$').firstMatch(input);
  if (m == null) return null;
  final line = int.tryParse(m.group(1)!);
  if (line == null || line < 1 || line > lineCount) return null;
  final column = m.group(2) == null ? 1 : (int.tryParse(m.group(2)!) ?? 1);
  return (line: line - 1, column: column < 1 ? 0 : column - 1);
}

/// 커서를 실제 줄 [line]·[column] 으로 옮기고 그 줄을 화면에 보인다. 접혀 있으면 편다.
void moveCursorTo(CodeLineEditingController c, int line, int column, {CodeChunkController? chunks}) {
  final real = line.clamp(0, c.codeLines.lineCount - 1);
  final l = revealLine(c, chunks, real).clamp(0, c.codeLines.length - 1);
  final col = column.clamp(0, c.codeLines[l].length);
  c.selection = CodeLineSelection.collapsed(index: l, offset: col);
  c.makeCursorCenterIfInvisible();
}

/// 대화상자를 띄워 이동한다. 옮겼으면 true.
Future<bool> showGoToLineDialog(
  BuildContext context,
  CodeLineEditingController controller, {
  CodeChunkController? chunks,
}) async {
  final lines = controller.codeLines;
  final target = await showDialog<({int line, int column})>(
    context: context,
    builder: (_) =>
        _GoToLineDialog(lineCount: lines.lineCount, current: realLineOf(lines, controller.selection.extentIndex)),
  );
  if (target == null) return false;
  moveCursorTo(controller, target.line, target.column, chunks: chunks);
  return true;
}

class _GoToLineDialog extends StatefulWidget {
  const _GoToLineDialog({required this.lineCount, required this.current});

  final int lineCount;
  final int current;

  @override
  State<_GoToLineDialog> createState() => _GoToLineDialogState();
}

class _GoToLineDialogState extends State<_GoToLineDialog> {
  late final _text = TextEditingController(text: '${widget.current + 1}')
    ..selection = TextSelection(baseOffset: 0, extentOffset: '${widget.current + 1}'.length);
  bool _invalid = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _go() {
    final target = parseGoTo(_text.text, widget.lineCount);
    if (target == null) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, target);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.goToLineTitle),
      content: SizedBox(
        width: 320,
        child: TextField(
          key: const ValueKey('go-to-line-field'),
          controller: _text,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9:, ]'))],
          decoration: InputDecoration(
            hintText: l10n.goToLineHint(widget.lineCount),
            helperText: _invalid ? null : l10n.goToLineHint(widget.lineCount),
            errorText: _invalid ? l10n.goToLineInvalid(widget.lineCount) : null,
          ),
          onChanged: (_) {
            if (_invalid) setState(() => _invalid = false);
          },
          onSubmitted: (_) => _go(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: _go, child: Text(l10n.goToLineGo)),
      ],
    );
  }
}
