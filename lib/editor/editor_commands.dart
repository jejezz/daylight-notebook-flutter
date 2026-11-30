// 편집 화면의 명령들 (명령 등록부, lib/commands/command.dart). 단축키·메뉴 막대·앱 바 툴팁이 모두 여기서 나온다.
// 단축키를 바꿀 때는 여기만 고친다 (UI_UX.md "추가 단축키" 표도 함께).
//
// 복사·붙여넣기·실행 취소·찾기 줄 안의 Enter 처럼 편집기가 직접 받는 키는 명령이 아니다.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../commands/command.dart';
import 'editor_document.dart';
import 'folding.dart';
import 'workspace.dart';
import '../core/text/convert.dart';
import '../l10n/app_localizations.dart';
import '../core/text/comments.dart';
import 'edit_ops.dart';
import '../core/text/line_ops.dart';

/// 명령 id. 바꾸지 않는다 (나중에 사용자 단축키 설정이 이 이름으로 저장된다).
abstract final class CommandIds {
  static const newFile = 'file.new';
  static const open = 'file.open';
  static const importClipboard = 'file.importClipboard';
  static const reopenClosed = 'file.reopenClosed';
  static const save = 'file.save';
  static const saveAs = 'file.saveAs';
  static const closeTab = 'file.closeTab';
  static const closeOtherTabs = 'file.closeOtherTabs';
  static const saveAll = 'file.saveAll';
  static const toggleComment = 'edit.toggleComment';
  static const toggleBlockComment = 'edit.toggleBlockComment';
  static const toggleWordWrap = 'view.toggleWordWrap';
  static const toggleFullScreen = 'view.toggleFullScreen';
  static const base64Encode = 'edit.base64Encode';
  static const base64Decode = 'edit.base64Decode';
  static const urlEncode = 'edit.urlEncode';
  static const urlDecode = 'edit.urlDecode';
  static const timestampToDate = 'edit.timestampToDate';
  static const dateToTimestamp = 'edit.dateToTimestamp';
  static const hashes = 'edit.hashes';
  static const find = 'edit.find';
  static const replace = 'edit.replace';
  static const goToLine = 'edit.goToLine';
  static const findInFolder = 'edit.findInFolder';
  static const sortLines = 'edit.sortLines';
  static const sortLinesDescending = 'edit.sortLinesDescending';
  static const sortLinesIgnoreCase = 'edit.sortLinesIgnoreCase';
  static const removeDuplicateLines = 'edit.removeDuplicateLines';
  static const removeEmptyLines = 'edit.removeEmptyLines';
  static const trimTrailing = 'edit.trimTrailing';
  static const joinLines = 'edit.joinLines';
  static const duplicateLines = 'edit.duplicateLines';
  static const upperCase = 'edit.upperCase';
  static const lowerCase = 'edit.lowerCase';
  static const titleCase = 'edit.titleCase';
  static const camelCase = 'edit.camelCase';
  static const pascalCase = 'edit.pascalCase';
  static const snakeCase = 'edit.snakeCase';
  static const kebabCase = 'edit.kebabCase';
  static const constantCase = 'edit.constantCase';
  static const formatDocument = 'edit.formatDocument';
  static const goToMatchingBracket = 'edit.goToMatchingBracket';
  static const toggleReadOnly = 'edit.toggleReadOnly';
  static const blockUp = 'edit.blockSelectUp';
  static const blockDown = 'edit.blockSelectDown';
  static const blockLeft = 'edit.blockSelectLeft';
  static const blockRight = 'edit.blockSelectRight';
  static const toggleBookmark = 'edit.toggleBookmark';
  static const nextBookmark = 'edit.nextBookmark';
  static const previousBookmark = 'edit.previousBookmark';
  static const clearBookmarks = 'edit.clearBookmarks';
  static const copyBookmarkedLines = 'edit.copyBookmarkedLines';
  static const deleteBookmarkedLines = 'edit.deleteBookmarkedLines';
  static const compactJson = 'edit.compactJson';
  static const zoomIn = 'view.zoomIn';
  static const zoomOut = 'view.zoomOut';
  static const zoomReset = 'view.zoomReset';
  static const foldAll = 'view.foldAll';
  static const unfoldAll = 'view.unfoldAll';
  static const toggleFold = 'view.toggleFold';
  static const markdownPreview = 'view.markdownPreview';
  static const splitPreview = 'view.splitPreview';
  static const openAsHex = 'view.openAsHex';
  static const openAsText = 'view.openAsText';
  static const compare = 'view.compare';
  static const settings = 'app.settings';
  static const commandPalette = 'app.commandPalette';
  static const quickOpen = 'file.quickOpen';
  static const openFolder = 'file.openFolder';
  static const toggleSidebar = 'view.toggleSidebar';
  static const moveToOtherPane = 'view.moveToOtherPane';
  static const focusOtherPane = 'view.focusOtherPane';
  static const toggleSplitAxis = 'view.toggleSplitAxis';
  static const unsplit = 'view.unsplit';
  static const showWhitespace = 'view.showWhitespace';
  static const showLineEnds = 'view.showLineEnds';
  static const revealInFolder = 'file.revealInFolder';
  static const copyPath = 'file.copyPath';
  static const openTerminal = 'file.openTerminal';
  static const shortcutList = 'app.shortcutList';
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

  /// 수정한 문서를 모두 저장한다 (F-01).
  void saveAll();

  /// [keep] 과 같은 화면의 다른 탭을 모두 닫는다 (F-02).
  void closeOthers(EditorDocument keep);

  /// 줄 바꿈을 켜고 끈다 (V-03).
  void toggleWordWrap();

  /// 전체 화면으로 드나든다 (V-13). 창을 바꿀 수 없으면(시험) [canFullScreen] 이 false.
  bool get canFullScreen;
  void toggleFullScreen();

  /// 고른 글을 바꾼다 (E-10). 고른 글이 없거나 바꿀 수 없으면 화면이 알린다.
  void convert(EditorDocument doc, TextConversion conversion);

  /// 고른 글(없으면 문서 전체)의 해시를 보인다 (E-10).
  void showHashes(EditorDocument doc);
  void goToLine(EditorDocument doc);
  void findInFolder();

  /// 정렬(E-09). 실패하면 화면이 알린다.
  void formatDocument(EditorDocument doc, {bool compact = false});
  void zoomIn();
  void zoomOut();
  void zoomReset();
  void openSettings();

  /// 명령 팔레트(S-08).
  void openCommandPalette();

  /// 빠른 파일 전환(S-08): 열린 탭과 최근 파일.
  void quickOpen();

  /// 폴더 사이드바(F-09)에 폴더를 연다.
  void openFolder();

  /// 폴더 사이드바를 보이고 숨긴다.
  void toggleSidebar();

  /// 지금 탭을 다른 쪽 화면으로 옮긴다 (F-10). 나뉘지 않았으면 좌우로 나눈다.
  void moveToOtherPane();

  /// 다른 쪽 화면의 편집기로 포커스를 옮긴다.
  void focusOtherPane();

  /// 지금 파일을 Hex 로([hex]) 또는 글로 다시 연다 (W-04).
  void reopenAs(EditorDocument doc, {required bool hex});

  /// 지금 탭을 다른 것과 비교한다 (W-07).
  void compareWith(EditorDocument doc);

  /// 공백·탭 보기를 켜고 끈다 (V-09).
  void toggleWhitespace();

  /// 줄끝 보기를 켜고 끈다 (V-09).
  void toggleLineEnds();

  /// 지금 파일을 파일 관리자에서 보인다 (O-06).
  void revealInFolder(EditorDocument doc);

  /// 지금 파일의 전체 경로를 클립보드에 (O-06).
  void copyPath(EditorDocument doc);

  /// 지금 파일의 폴더(없으면 사이드바의 폴더)에서 터미널을 연다 (O-06).
  void openTerminal();

  /// 단축키 목록 (A-03).
  void showShortcuts();

  /// 북마크한 줄을 클립보드에 (S-06).
  void copyBookmarkedLines(EditorDocument doc);
}

typedef _K = LogicalKeyboardKey;

/// 지금 상태(열린 문서, 닫은 탭)로 명령 목록을 만든다.
CommandRegistry editorCommands(EditorCommandHost h) {
  final ws = h.workspace;
  final doc = ws.active;
  final hasDoc = doc != null;
  // 글 문서 (그림 W-02 은 뷰어로만 본다: 저장·찾기·줄 명령이 없다).
  final textDoc = hasDoc && !doc.viewOnly;
  // 줄 작업·대소문자: 고칠 수 있는 문서에서만 (E-06, E-07).
  final editable = hasDoc && doc.readOnly == null;
  final language = doc?.language.id;
  // 주석 전환 (E-03): 주석이 있는 언어의 고칠 수 있는 문서.
  final comments = doc != null && editable ? commentStyleFor(doc.language.id, fileName: doc.fileName) : null;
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
      enabled: textDoc,
      run: () => withDoc(h.save),
    ),
    Command(
      id: CommandIds.saveAs,
      label: (l) => l.menuSaveAs,
      keys: const [CommandKey(_K.keyS, mod: true, shift: true)],
      enabled: textDoc,
      run: () => withDoc((d) => h.save(d, saveAs: true)),
    ),
    Command(
      id: CommandIds.saveAll,
      label: (l) => l.menuSaveAll,
      keys: const [CommandKey(_K.keyS, mod: true, alt: true)],
      // 수정했는지는 보지 않는다: 입력할 때마다 단축키 표를 다시 만들지 않는다.
      enabled: ws.documents.any((d) => !d.viewOnly),
      run: h.saveAll,
    ),
    Command(
      id: CommandIds.closeOtherTabs,
      label: (l) => l.menuCloseOtherTabs,
      enabled: hasDoc && ws.documentsIn(ws.focusedPane).length > 1,
      run: () => withDoc(h.closeOthers),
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
      enabled: textDoc,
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
      enabled: textDoc,
      run: () => withDoc((d) => d.find.replaceMode()),
    ),
    Command(
      id: CommandIds.goToLine,
      label: (l) => l.menuGoToLine,
      // macOS 도 ⌃G: ⌘G 는 macOS 에서 "다음 찾기"다.
      keys: const [CommandKey(_K.keyG, control: true)],
      enabled: textDoc,
      run: () => withDoc(h.goToLine),
    ),
    Command(
      id: CommandIds.findInFolder,
      label: (l) => l.menuFindInFolder,
      keys: const [CommandKey(_K.keyF, mod: true, shift: true)],
      run: h.findInFolder,
    ),
    // 줄 작업·대소문자·이름 표기 (edit_ops.dart). ⌘D 는 편집기의 줄 지우기라 복제는 ⌘⇧D.
    Command(
      id: CommandIds.sortLines,
      label: (l) => l.menuSortAscending,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.sortAscending)),
    ),
    Command(
      id: CommandIds.sortLinesDescending,
      label: (l) => l.menuSortDescending,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.sortDescending)),
    ),
    Command(
      id: CommandIds.sortLinesIgnoreCase,
      label: (l) => l.menuSortIgnoreCase,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.sortIgnoreCase)),
    ),
    Command(
      id: CommandIds.removeDuplicateLines,
      label: (l) => l.menuRemoveDuplicates,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.removeDuplicates)),
    ),
    Command(
      id: CommandIds.removeEmptyLines,
      label: (l) => l.menuRemoveEmpty,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.removeEmpty)),
    ),
    Command(
      id: CommandIds.trimTrailing,
      label: (l) => l.menuTrimTrailing,
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.trimTrailing)),
    ),
    Command(
      id: CommandIds.joinLines,
      label: (l) => l.menuJoinLines,
      keys: const [CommandKey(_K.keyJ, mod: true)],
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.join)),
    ),
    Command(
      id: CommandIds.duplicateLines,
      label: (l) => l.menuDuplicateLines,
      keys: const [CommandKey(_K.keyD, mod: true, shift: true)],
      enabled: editable,
      run: () => withDoc((d) => applyLineOpTo(d, LineOp.duplicate)),
    ),
    Command(
      id: CommandIds.upperCase,
      label: (l) => l.menuUpperCase,
      keys: const [CommandKey(_K.keyU, mod: true, shift: true)],
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.upper)),
    ),
    Command(
      id: CommandIds.lowerCase,
      label: (l) => l.menuLowerCase,
      keys: const [CommandKey(_K.keyU, mod: true)],
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.lower)),
    ),
    Command(
      id: CommandIds.titleCase,
      label: (l) => l.menuTitleCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.title)),
    ),
    Command(
      id: CommandIds.camelCase,
      label: (l) => l.menuCamelCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.camel)),
    ),
    Command(
      id: CommandIds.pascalCase,
      label: (l) => l.menuPascalCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.pascal)),
    ),
    Command(
      id: CommandIds.snakeCase,
      label: (l) => l.menuSnakeCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.snake)),
    ),
    Command(
      id: CommandIds.kebabCase,
      label: (l) => l.menuKebabCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.kebab)),
    ),
    Command(
      id: CommandIds.constantCase,
      label: (l) => l.menuConstantCase,
      enabled: editable,
      run: () => withDoc((d) => changeCaseIn(d, TextCase.constant)),
    ),
    // 주석 전환 (E-03). 편집기에 포커스가 있으면 편집기가 같은 키를 먼저 받아 같은 일을 한다.
    Command(
      id: CommandIds.toggleComment,
      label: (l) => l.menuToggleComment,
      keys: const [CommandKey(_K.slash, mod: true)],
      enabled: comments != null,
      run: () => withDoc((d) => toggleCommentIn(d)),
    ),
    Command(
      id: CommandIds.toggleBlockComment,
      label: (l) => l.menuToggleBlockComment,
      keys: const [CommandKey(_K.slash, mod: true, shift: true)],
      enabled: comments?.block != null,
      run: () => withDoc((d) => toggleCommentIn(d, block: true)),
    ),
    // 변환 도구 (E-10): 고른 글을 바꾼다. 선택은 보지 않고 켜 둔다 — 커서를 옮길 때마다 명령 표를 다시 만들지 않는다.
    for (final (id, conversion, label) in <(String, TextConversion, String Function(AppLocalizations))>[
      (CommandIds.base64Encode, TextConversion.base64Encode, (l) => l.menuBase64Encode),
      (CommandIds.base64Decode, TextConversion.base64Decode, (l) => l.menuBase64Decode),
      (CommandIds.urlEncode, TextConversion.urlEncode, (l) => l.menuUrlEncode),
      (CommandIds.urlDecode, TextConversion.urlDecode, (l) => l.menuUrlDecode),
      (CommandIds.timestampToDate, TextConversion.timestampToDate, (l) => l.menuTimestampToDate),
      (CommandIds.dateToTimestamp, TextConversion.dateToTimestamp, (l) => l.menuDateToTimestamp),
    ])
      Command(id: id, label: label, enabled: editable, run: () => withDoc((d) => h.convert(d, conversion))),
    Command(
      id: CommandIds.hashes,
      label: (l) => l.menuHashes,
      enabled: textDoc,
      run: () => withDoc(h.showHashes),
    ),
    // 읽기 전용 켜기·끄기 (F-08).
    Command(
      id: CommandIds.toggleReadOnly,
      label: (l) => l.menuToggleReadOnly,
      enabled: doc != null && doc.canToggleReadOnly,
      run: () => withDoc((d) => d.toggleReadOnly()),
    ),
    // 짝 괄호로 (S-07): VS Code 의 ⌘⇧\, Windows·Linux 는 Notepad++ 의 Ctrl+B 도.
    Command(
      id: CommandIds.goToMatchingBracket,
      label: (l) => l.menuGoToMatchingBracket,
      keys: const [
        CommandKey(_K.backslash, mod: true, shift: true),
        CommandKey(_K.keyB, control: true, platform: KeyPlatform.other),
      ],
      enabled: textDoc,
      run: () => withDoc((d) => goToMatchingBracket(d)),
    ),
    // 키보드 블록 선택 (S-03): Windows·Linux 는 Notepad++ 의 Alt+Shift+화살표 (editor_shortcuts.dart 가 비워 둔다),
    // macOS 는 ⌥⇧화살표가 낱말 선택이라 VS Code 와 같은 ⌥⇧⌘화살표.
    Command(
      id: CommandIds.blockUp,
      label: (l) => l.menuBlockUp,
      keys: const [
        CommandKey(_K.arrowUp, mod: true, alt: true, shift: true, platform: KeyPlatform.mac),
        CommandKey(_K.arrowUp, alt: true, shift: true, platform: KeyPlatform.other),
      ],
      enabled: textDoc,
      run: () => withDoc((d) => extendBlock(d, AxisDirection.up)),
    ),
    Command(
      id: CommandIds.blockDown,
      label: (l) => l.menuBlockDown,
      keys: const [
        CommandKey(_K.arrowDown, mod: true, alt: true, shift: true, platform: KeyPlatform.mac),
        CommandKey(_K.arrowDown, alt: true, shift: true, platform: KeyPlatform.other),
      ],
      enabled: textDoc,
      run: () => withDoc((d) => extendBlock(d, AxisDirection.down)),
    ),
    Command(
      id: CommandIds.blockLeft,
      label: (l) => l.menuBlockLeft,
      keys: const [
        CommandKey(_K.arrowLeft, mod: true, alt: true, shift: true, platform: KeyPlatform.mac),
        CommandKey(_K.arrowLeft, alt: true, shift: true, platform: KeyPlatform.other),
      ],
      enabled: textDoc,
      run: () => withDoc((d) => extendBlock(d, AxisDirection.left)),
    ),
    Command(
      id: CommandIds.blockRight,
      label: (l) => l.menuBlockRight,
      keys: const [
        CommandKey(_K.arrowRight, mod: true, alt: true, shift: true, platform: KeyPlatform.mac),
        CommandKey(_K.arrowRight, alt: true, shift: true, platform: KeyPlatform.other),
      ],
      enabled: textDoc,
      run: () => withDoc((d) => extendBlock(d, AxisDirection.right)),
    ),
    // 북마크 (S-06): Notepad++ 와 같은 키. 북마크가 없으면 아무것도 하지 않는다 (북마크가 바뀔 때마다 단축키 표를
    // 다시 만들지 않으려고, 문서가 있으면 늘 켜 둔다).
    Command(
      id: CommandIds.toggleBookmark,
      label: (l) => l.menuToggleBookmark,
      keys: const [CommandKey(_K.f2, mod: true)],
      enabled: textDoc,
      run: () =>
          withDoc((d) => d.toggleBookmark(realLineOf(d.controller.codeLines, d.controller.selection.extentIndex))),
    ),
    Command(
      id: CommandIds.nextBookmark,
      label: (l) => l.menuNextBookmark,
      keys: const [CommandKey(_K.f2)],
      enabled: textDoc,
      run: () => withDoc((d) => goToBookmark(d)),
    ),
    Command(
      id: CommandIds.previousBookmark,
      label: (l) => l.menuPreviousBookmark,
      keys: const [CommandKey(_K.f2, shift: true)],
      enabled: textDoc,
      run: () => withDoc((d) => goToBookmark(d, backwards: true)),
    ),
    Command(
      id: CommandIds.clearBookmarks,
      label: (l) => l.menuClearBookmarks,
      enabled: textDoc,
      run: () => withDoc((d) => d.clearBookmarks()),
    ),
    Command(
      id: CommandIds.copyBookmarkedLines,
      label: (l) => l.menuCopyBookmarkedLines,
      enabled: textDoc,
      run: () => withDoc(h.copyBookmarkedLines),
    ),
    Command(
      id: CommandIds.deleteBookmarkedLines,
      label: (l) => l.menuDeleteBookmarkedLines,
      enabled: editable,
      run: () => withDoc(deleteBookmarkedLines),
    ),
    // 정렬: VS Code 와 같은 ⇧⌥F.
    Command(
      id: CommandIds.formatDocument,
      label: (l) => l.menuFormatDocument,
      keys: const [CommandKey(_K.keyF, shift: true, alt: true)],
      enabled: editable && (language == 'json' || language == 'xml'),
      run: () => withDoc(h.formatDocument),
    ),
    Command(
      id: CommandIds.compactJson,
      label: (l) => l.menuCompactJson,
      enabled: editable && language == 'json',
      run: () => withDoc((d) => h.formatDocument(d, compact: true)),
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
      enabled: textDoc,
      run: () => withDoc((d) => foldAll(d.chunks)),
    ),
    Command(
      id: CommandIds.unfoldAll,
      label: (l) => l.menuUnfoldAll,
      keys: const [CommandKey(_K.digit0, alt: true, shift: true)],
      enabled: textDoc,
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
      enabled: textDoc,
      run: () => withDoc((d) => toggleFoldAtCursor(d.controller, d.chunks)),
    ),
    Command(
      id: CommandIds.markdownPreview,
      label: (l) => l.actionPreview,
      // ⌘⇧V 는 클립보드에서 가져오기라 M.
      keys: const [CommandKey(_K.keyM, mod: true, shift: true)],
      enabled: doc?.hasViewer ?? false,
      run: () => withDoc((d) => d.togglePreview()),
    ),
    // 비교 (W-07): 지금 글 탭과 다른 탭·저장된 것·파일.
    Command(
      id: CommandIds.compare,
      label: (l) => l.menuCompare,
      enabled: textDoc,
      run: () => withDoc(h.compareWith),
    ),
    // Hex (W-04): 저장된 파일을 Hex 로, Hex 로 보던 것을 글로. 고친 글은 먼저 저장해야 한다.
    Command(
      id: CommandIds.openAsHex,
      label: (l) => l.menuOpenAsHex,
      enabled: doc != null && doc.path != null && !doc.hex && !doc.dirty,
      run: () => withDoc((d) => h.reopenAs(d, hex: true)),
    ),
    Command(
      id: CommandIds.openAsText,
      label: (l) => l.menuOpenAsText,
      enabled: doc?.hex ?? false,
      run: () => withDoc((d) => h.reopenAs(d, hex: false)),
    ),
    // 나란히 미리 보기 (W-01). VS Code 의 ⌘K V 같은 이어 누르기 키가 없어 단축키는 두지 않는다 (도구 줄 단추·메뉴·팔레트).
    Command(
      id: CommandIds.splitPreview,
      label: (l) => l.actionSplitPreview,
      enabled: doc?.hasViewer ?? false,
      run: () => withDoc((d) => d.toggleSplitPreview()),
    ),
    // ── 앱
    // 명령 팔레트·빠른 파일 전환 (VS Code 와 같은 키).
    Command(
      id: CommandIds.commandPalette,
      label: (l) => l.menuCommandPalette,
      keys: const [CommandKey(_K.keyP, mod: true, shift: true)],
      run: h.openCommandPalette,
    ),
    Command(
      id: CommandIds.quickOpen,
      label: (l) => l.menuQuickOpen,
      keys: const [CommandKey(_K.keyP, mod: true)],
      run: h.quickOpen,
    ),
    // 폴더 사이드바 (F-09): VS Code 의 탐색기와 같은 ⌘⇧E.
    Command(id: CommandIds.openFolder, label: (l) => l.sidebarOpenFolder, run: h.openFolder),
    Command(
      id: CommandIds.toggleSidebar,
      label: (l) => l.menuToggleSidebar,
      keys: const [CommandKey(_K.keyE, mod: true, shift: true)],
      run: h.toggleSidebar,
    ),
    // 파일 위치 (O-06): 저장된 파일에서만. 터미널은 사이드바의 폴더로도 연다.
    Command(
      id: CommandIds.revealInFolder,
      label: (l) => l.menuRevealInFolder,
      enabled: doc?.path != null,
      run: () => withDoc((d) => d.path == null ? null : h.revealInFolder(d)),
    ),
    Command(
      id: CommandIds.copyPath,
      label: (l) => l.menuCopyPath,
      enabled: doc?.path != null,
      run: () => withDoc((d) => d.path == null ? null : h.copyPath(d)),
    ),
    Command(
      id: CommandIds.openTerminal,
      label: (l) => l.menuOpenTerminal,
      enabled: doc?.path != null || ws.sidebar.folder != null,
      run: h.openTerminal,
    ),
    Command(id: CommandIds.shortcutList, label: (l) => l.shortcutsTitle, run: h.showShortcuts),
    // 공백 문자 보기 (V-09): 설정이라 문서가 없어도 켜고 끈다.
    // 전체 화면 (V-13). macOS 는 창 메뉴의 OS 항목(⌃⌘F)이 맡고, Windows·Linux 는 F11.
    Command(
      id: CommandIds.toggleFullScreen,
      label: (l) => l.menuFullScreen,
      keys: const [CommandKey(_K.f11, platform: KeyPlatform.other)],
      enabled: h.canFullScreen,
      run: h.toggleFullScreen,
    ),
    // 줄 바꿈 (V-03): VS Code 와 같은 ⌥Z·Alt+Z.
    Command(
      id: CommandIds.toggleWordWrap,
      label: (l) => l.menuWordWrap,
      keys: const [CommandKey(_K.keyZ, alt: true)],
      run: h.toggleWordWrap,
    ),
    Command(id: CommandIds.showWhitespace, label: (l) => l.menuShowWhitespace, run: h.toggleWhitespace),
    Command(id: CommandIds.showLineEnds, label: (l) => l.menuShowLineEnds, run: h.toggleLineEnds),
    // 화면 분할 (F-10): 옮기기는 VS Code 의 화면 나누기 키(⌘\ / Ctrl+\), 오가기는 Notepad++ 의 F8.
    Command(
      id: CommandIds.moveToOtherPane,
      label: (l) => l.menuMoveToOtherPane,
      keys: const [CommandKey(_K.backslash, mod: true)],
      enabled: ws.canMoveToOtherPane,
      run: h.moveToOtherPane,
    ),
    Command(
      id: CommandIds.focusOtherPane,
      label: (l) => l.menuFocusOtherPane,
      keys: const [CommandKey(_K.f8)],
      enabled: ws.isSplit,
      run: h.focusOtherPane,
    ),
    Command(
      id: CommandIds.toggleSplitAxis,
      label: (l) => l.menuToggleSplitAxis,
      enabled: ws.isSplit,
      run: () => ws.setSplitAxis(ws.split == SplitAxis.row ? SplitAxis.column : SplitAxis.row),
    ),
    Command(id: CommandIds.unsplit, label: (l) => l.menuUnsplit, enabled: ws.isSplit, run: ws.unsplit),
    Command(
      id: CommandIds.settings,
      label: (l) => l.settingsTitle,
      keys: const [CommandKey(_K.comma, mod: true)],
      run: h.openSettings,
    ),
  ]);
}
