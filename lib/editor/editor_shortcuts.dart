// 편집기 키 배치 (포크의 CodeShortcutsActivatorsBuilder). macOS 는 포크 기본 그대로.
//
// Windows·Linux: 포크 기본이 macOS 식이라 Ctrl+←→ 가 줄 처음·끝, Alt+←→ 가 낱말 단위였다. Windows 의 관례대로
// Ctrl+←→ 를 낱말 단위, Home·End 를 줄 처음·끝, Ctrl+Home·End 를 문서 처음·끝으로 바꾼다. 그러면 Alt+Shift+화살표가
// 비어 Notepad++ 와 같은 키보드 블록 선택(S-03, editor_commands.dart)에 쓴다.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

class AppShortcutsBuilder extends CodeShortcutsActivatorsBuilder {
  const AppShortcutsBuilder();

  static final _default = DefaultCodeShortcutsActivatorsBuilder();

  static const _windows = <CodeShortcutType, List<ShortcutActivator>>{
    CodeShortcutType.cursorMoveLineStart: [SingleActivator(LogicalKeyboardKey.home)],
    CodeShortcutType.cursorMoveLineEnd: [SingleActivator(LogicalKeyboardKey.end)],
    CodeShortcutType.cursorMovePageStart: [SingleActivator(LogicalKeyboardKey.home, control: true)],
    CodeShortcutType.cursorMovePageEnd: [SingleActivator(LogicalKeyboardKey.end, control: true)],
    CodeShortcutType.cursorMoveWordBoundaryBackward: [SingleActivator(LogicalKeyboardKey.arrowLeft, control: true)],
    CodeShortcutType.cursorMoveWordBoundaryForward: [SingleActivator(LogicalKeyboardKey.arrowRight, control: true)],
    // 포크의 이름은 Forward 가 ← 다 (그대로 따른다).
    CodeShortcutType.selectionExtendWordBoundaryForward: [
      SingleActivator(LogicalKeyboardKey.arrowLeft, control: true, shift: true),
    ],
    CodeShortcutType.selectionExtendWordBoundaryBackward: [
      SingleActivator(LogicalKeyboardKey.arrowRight, control: true, shift: true),
    ],
  };

  static bool get _mac => defaultTargetPlatform == TargetPlatform.macOS;

  @override
  List<ShortcutActivator>? build(CodeShortcutType type) {
    if (!_mac) {
      final own = _windows[type];
      if (own != null) return own;
    }
    return _default.build(type);
  }
}
