// 편집 화면의 명령들 (명령 등록부, lib/commands/command.dart). 단축키·메뉴 막대·앱 바 툴팁이 모두 여기서 나온다.
// 단축키를 바꿀 때는 여기만 고친다 (UI_UX.md "추가 단축키" 표도 함께).
//
// 복사·붙여넣기·실행 취소·찾기 줄 안의 Enter 처럼 편집기가 직접 받는 키는 명령이 아니다.

import 'package:flutter/services.dart';

import '../commands/command.dart';
import 'editor_document.dart';
import 'folding.dart';
import 'workspace.dart';

/// 명령 id. 바꾸지 않는다 (나중에 사용자 단축키 설정이 이 이름으로 저장된다).
abstract final class CommandIds {
  static const newFile = 'file.new';
  static const open = 'file.open';
  static const importClipboard = 'file.importClipboard';
  static const reopenClosed = 'file.reopenClosed';
  static const save = 'file.save';
  static const saveAs = 'file.saveAs';
  static const closeTab = 'file.closeTab';
  static const find = 'edit.find';
  static const replace = 'edit.replace';
  static const goToLine = 'edit.goToLine';
  static const findInFolder = 'edit.findInFolder';
  static const zoomIn = 'view.zoomIn';
  static const zoomOut = 'view.zoomOut';
  static const zoomReset = 'view.zoomReset';
  static const foldAll = 'view.foldAll';
  static const unfoldAll = 'view.unfoldAll';
  static const toggleFold = 'view.toggleFold';
  static const markdownPreview = 'view.markdownPreview';
  static const settings = 'app.settings';
}

/// 명령이 부르는 화면의 동작. 편집 화면(WorkspaceScreen)이 채운다. 시험은 가짜로 채운다.
abstract interface class EditorCommandHost {
  Workspace get workspace;
  void newFile();
  void open();
  void importClipboard();
  void reopenClosed();
  void save(EditorDocument doc, {bool saveAs});
  void close(EditorDocument doc);
  void goToLine(EditorDocument doc);
  void findInFolder();
  void zoomIn();
  void zoomOut();
  void zoomReset();
  void openSettings();
}

typedef _K = LogicalKeyboardKey;

/// 지금 상태(열린 문서, 닫은 탭)로 명령 목록을 만든다.
CommandRegistry editorCommands(EditorCommandHost h) {
  final ws = h.workspace;
  final doc = ws.active;
  final hasDoc = doc != null;
  void withDoc(void Function(EditorDocument d) f) {
    final d = ws.active;
    if (d != null) f(d);
  }

  return CommandRegistry([
    // ── 파일
    Command(
      id: CommandIds.newFile,
      label: (l) => l.actionNewFile,
      keys: const [CommandKey(_K.keyN, mod: true)],
      run: h.newFile,
    ),
    Command(id: CommandIds.open, label: (l) => l.menuOpen, keys: const [CommandKey(_K.keyO, mod: true)], run: h.open),
    Command(
      id: CommandIds.importClipboard,
      label: (l) => l.actionFromClipboard,
      keys: const [CommandKey(_K.keyV, mod: true, shift: true)],
      run: h.importClipboard,
    ),
    Command(
      id: CommandIds.reopenClosed,
      label: (l) => l.menuReopenClosed,
      keys: const [CommandKey(_K.keyT, mod: true, shift: true)],
      enabled: ws.canReopenClosed,
      run: h.reopenClosed,
    ),
    Command(
      id: CommandIds.save,
      label: (l) => l.actionSave,
      keys: const [CommandKey(_K.keyS, mod: true)],
      enabled: hasDoc,
      run: () => withDoc(h.save),
    ),
    Command(
      id: CommandIds.saveAs,
      label: (l) => l.menuSaveAs,
      keys: const [CommandKey(_K.keyS, mod: true, shift: true)],
      enabled: hasDoc,
      run: () => withDoc((d) => h.save(d, saveAs: true)),
    ),
    Command(
      id: CommandIds.closeTab,
      label: (l) => l.actionCloseTab,
      keys: const [CommandKey(_K.keyW, mod: true)],
      enabled: hasDoc,
      run: () => withDoc(h.close),
    ),
    // ── 편집. 편집기에 포커스가 있으면 편집기가 찾기·바꾸기 키를 먼저 받는다 (같은 동작).
    Command(
      id: CommandIds.find,
      label: (l) => l.menuFind,
      keys: const [CommandKey(_K.keyF, mod: true)],
      enabled: hasDoc,
      run: () => withDoc((d) => d.find.findMode()),
    ),
    Command(
      id: CommandIds.replace,
      label: (l) => l.menuReplace,
      keys: const [
        CommandKey(_K.keyF, mod: true, alt: true),
        // Notepad++ 와 같은 바꾸기 단축키 (macOS 의 ⌃H 는 지우기라 쓰지 않는다).
        CommandKey(_K.keyH, control: true, platform: KeyPlatform.other),
      ],
      enabled: hasDoc,
      run: () => withDoc((d) => d.find.replaceMode()),
    ),
    Command(
      id: CommandIds.goToLine,
      label: (l) => l.menuGoToLine,
      // macOS 도 ⌃G: ⌘G 는 macOS 에서 "다음 찾기"다.
      keys: const [CommandKey(_K.keyG, control: true)],
      enabled: hasDoc,
      run: () => withDoc(h.goToLine),
    ),
    Command(
      id: CommandIds.findInFolder,
      label: (l) => l.menuFindInFolder,
      keys: const [CommandKey(_K.keyF, mod: true, shift: true)],
      run: h.findInFolder,
    ),
    // ── 보기
    Command(
      id: CommandIds.zoomIn,
      label: (l) => l.menuZoomIn,
      keys: const [
        CommandKey(_K.equal, mod: true),
        CommandKey(_K.equal, mod: true, shift: true), // +
        CommandKey(_K.numpadAdd, mod: true),
      ],
      run: h.zoomIn,
    ),
    Command(
      id: CommandIds.zoomOut,
      label: (l) => l.menuZoomOut,
      keys: const [CommandKey(_K.minus, mod: true), CommandKey(_K.numpadSubtract, mod: true)],
      run: h.zoomOut,
    ),
    Command(
      id: CommandIds.zoomReset,
      label: (l) => l.menuZoomReset,
      keys: const [CommandKey(_K.digit0, mod: true), CommandKey(_K.numpad0, mod: true)],
      run: h.zoomReset,
    ),
    // 접기: Notepad++ 의 Alt+0 / Alt+Shift+0, 커서 구간은 VS Code 와 같은 키.
    Command(
      id: CommandIds.foldAll,
      label: (l) => l.menuFoldAll,
      keys: const [CommandKey(_K.digit0, alt: true)],
      enabled: hasDoc,
      run: () => withDoc((d) => foldAll(d.chunks)),
    ),
    Command(
      id: CommandIds.unfoldAll,
      label: (l) => l.menuUnfoldAll,
      keys: const [CommandKey(_K.digit0, alt: true, shift: true)],
      enabled: hasDoc,
      run: () => withDoc((d) => unfoldAll(d.controller, d.chunks)),
    ),
    Command(
      id: CommandIds.toggleFold,
      label: (l) => l.menuToggleFold,
      keys: const [
        CommandKey(_K.bracketLeft, mod: true, alt: true, platform: KeyPlatform.mac),
        CommandKey(_K.bracketRight, mod: true, alt: true, platform: KeyPlatform.mac),
        CommandKey(_K.bracketLeft, mod: true, shift: true, platform: KeyPlatform.other),
        CommandKey(_K.bracketRight, mod: true, shift: true, platform: KeyPlatform.other),
      ],
      enabled: hasDoc,
      run: () => withDoc((d) => toggleFoldAtCursor(d.controller, d.chunks)),
    ),
    Command(
      id: CommandIds.markdownPreview,
      label: (l) => l.actionPreview,
      // ⌘⇧V 는 클립보드에서 가져오기라 M.
      keys: const [CommandKey(_K.keyM, mod: true, shift: true)],
      enabled: doc?.isMarkdown ?? false,
      run: () => withDoc((d) => d.togglePreview()),
    ),
    // ── 앱
    Command(
      id: CommandIds.settings,
      label: (l) => l.settingsTitle,
      keys: const [CommandKey(_K.comma, mod: true)],
      run: h.openSettings,
    ),
  ]);
}
