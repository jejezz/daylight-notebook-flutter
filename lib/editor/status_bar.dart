// 상태 줄 (FEATURES.md V-07): 줄·열, 선택 길이, 읽기 전용·큰 파일 표시, 언어, 인코딩, 줄끝, 크기.
// 언어·인코딩·줄끝은 눌러서 바꾼다 (V-01 직접 지정, C-04 다른 인코딩으로 다시 열기·변환, C-07 줄끝 변환).
// 커서가 움직일 때마다 다시 그리므로 글 전체를 만들지 않는다: 선택 길이도 선택한 줄만 센다.

import '../core/text/indent.dart';

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import '../core/document/document_io.dart';
import '../core/document/text_format.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'editor_document.dart';
import 'file_language.dart';
import 'folding.dart';
import '../theme/app_icons.dart';

/// 인코딩 메뉴에서 고른 것.
sealed class EncodingAction {
  const EncodingAction();
}

/// 디스크의 바이트를 이 인코딩으로 다시 해석한다.
class ReopenWith extends EncodingAction {
  const ReopenWith(this.encoding);
  final TextEncoding encoding;
}

/// 글을 이 형식으로 저장하도록 바꾼다 (다음 저장 때 변환).
class SaveAs extends EncodingAction {
  const SaveAs(this.encoding, {this.bom = false});
  final TextEncoding encoding;
  final bool bom;
}

/// "그 밖의 인코딩…" (C-05): 화면이 고르기 창을 띄운 뒤 [ReopenWith] 또는 [SaveAs] 로 한다.
class PickOther extends EncodingAction {
  const PickOther({required this.reopen});
  final bool reopen;
}

/// 들여쓰기 메뉴에서 고른 것 (E-05).
sealed class IndentAction {
  const IndentAction(this.style);
  final IndentStyle style;
}

/// 방식만 바꾼다.
final class UseIndent extends IndentAction {
  const UseIndent(super.style);
}

/// 줄 앞의 들여쓰기를 그 방식으로 다시 쓴다.
final class ConvertIndent extends IndentAction {
  const ConvertIndent(super.style);
}

class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.document,
    required this.onLanguage,
    required this.onEncoding,
    required this.onLineEnding,
    this.onIndent,
    this.onToggleReadOnly,
    this.onPosition,
    this.zoomPercent,
    this.onResetZoom,
  });

  final EditorDocument document;
  final ValueChanged<FileLanguage> onLanguage;
  final ValueChanged<EncodingAction> onEncoding;
  final ValueChanged<LineEnding> onLineEnding;

  /// 들여쓰기 칸의 메뉴 (E-05). 없으면 칸을 보이지 않는다.
  final ValueChanged<IndentAction>? onIndent;

  /// 읽기 전용 표시를 누르면 (풀 수 있는 이유일 때) 켜고 끈다 (F-08).
  final VoidCallback? onToggleReadOnly;

  /// 위치를 누르면 줄 이동 (S-05).
  final VoidCallback? onPosition;

  /// 편집기 배율 (V-04). 100 이 아닐 때만 보이고, 누르면 기본 크기로.
  final int? zoomPercent;
  final VoidCallback? onResetZoom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textStyle = theme.textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant, fontSize: 12);
    final doc = document;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SizedBox(
        height: 26,
        child: DefaultTextStyle(
          style: textStyle,
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.xs),
              // 커서 위치만 따로 다시 그린다.
              Tooltip(
                message: l10n.statusPositionTooltip,
                child: InkWell(
                  onTap: onPosition,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
                    child: ListenableBuilder(
                      listenable: doc.controller,
                      builder: (context, _) =>
                          Text(_position(l10n, doc.controller), key: const ValueKey('status-position')),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (zoomPercent case final percent? when percent != 100)
                Tooltip(
                  message: l10n.statusZoomReset,
                  child: InkWell(
                    onTap: onResetZoom,
                    child: _Cell(child: Text('$percent%', key: const ValueKey('status-zoom'))),
                  ),
                ),
              if (doc.readOnly != null)
                _Badge(
                  l10n.statusReadOnly,
                  key: const ValueKey('status-read-only'),
                  tooltip: _readOnlyReason(l10n, doc.readOnly!),
                  onTap: doc.readOnly!.canUnlock ? onToggleReadOnly : null,
                ),
              if (_large(doc)) _Badge(l10n.statusLargeFile, tooltip: l10n.statusLargeFileTooltip),
              if (onIndent != null) _indent(l10n, doc),
              _language(l10n, doc),
              _encoding(l10n, doc, scheme),
              _lineEnding(l10n, doc, scheme),
              if (doc.diskLength case final size?) _Cell(child: Text(formatSize(size))),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  static bool _large(EditorDocument d) =>
      d.longLines || (d.diskLength != null && sizeClassOf(d.diskLength!) != SizeClass.normal);

  /// 큰 파일이면 접기·짝 괄호·자동 완성을 끈다 (PLAN.md §4.3). 편집 화면도 같은 판정을 쓴다.
  static bool highlightOn(EditorDocument d) => !_large(d);

  /// 구문 강조. 큰 파일(2–50 MB)도 한다 — 2만 줄 넘는 문서는 포크가 보이는 부분 둘레만 강조한다 (M4 3단계, P2).
  /// 아주 긴 줄이 있는 문서만 끈다 (한 줄을 강조하는 데 오래 걸린다).
  static bool syntaxOn(EditorDocument d) => !d.longLines;

  String _position(AppLocalizations l10n, CodeLineEditingController c) {
    final s = c.selection;
    // 접힌 줄이 있어도 실제 줄 번호를 보인다.
    final position = l10n.statusLineColumn(realLineOf(c.codeLines, s.extentIndex) + 1, s.extentOffset + 1);
    final (lines, chars) = selectionSize(c);
    if (chars == 0) return position;
    return lines > 1
        ? '$position  ${l10n.statusSelectionLines(chars, lines)}'
        : '$position  ${l10n.statusSelection(chars)}';
  }

  Widget _language(AppLocalizations l10n, EditorDocument doc) {
    final current = doc.language;
    return PopupMenuButton<FileLanguage>(
      tooltip: l10n.statusLanguageTooltip,
      initialValue: current,
      onSelected: onLanguage,
      itemBuilder: (context) => [
        for (final lang in FileLanguage.all)
          _checkItem(lang, lang.isPlain ? l10n.languagePlain : lang.label, checked: lang.id == current.id),
      ],
      child: _Cell(child: Text(current.isPlain ? l10n.languagePlain : current.label)),
    );
  }

  Widget _encoding(AppLocalizations l10n, EditorDocument doc, ColorScheme scheme) {
    final canReopen = doc.path != null && !doc.dirty;
    PopupMenuItem<EncodingAction> item(EncodingAction value, String label, {bool enabled = true}) =>
        _item(value, label, enabled: enabled);
    return PopupMenuButton<EncodingAction>(
      tooltip: doc.encodingConfident ? l10n.statusEncodingTooltip : l10n.statusEncodingUnsure,
      onSelected: onEncoding,
      itemBuilder: (context) => [
        _header<EncodingAction>(l10n.encodingReopenHeader),
        for (final e in TextEncoding.values)
          if (e.common) item(ReopenWith(e), e.label, enabled: canReopen),
        item(const PickOther(reopen: true), l10n.encodingOther, enabled: canReopen),
        const PopupMenuDivider(),
        _header<EncodingAction>(l10n.encodingConvertHeader),
        item(const SaveAs(TextEncoding.utf8), 'UTF-8'),
        item(const SaveAs(TextEncoding.utf8, bom: true), 'UTF-8 BOM'),
        item(const SaveAs(TextEncoding.utf16le, bom: true), 'UTF-16 LE BOM'),
        item(const SaveAs(TextEncoding.utf16be, bom: true), 'UTF-16 BE BOM'),
        item(const SaveAs(TextEncoding.cp949), 'CP949'),
        item(const PickOther(reopen: false), l10n.encodingOther),
      ],
      child: _Cell(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!doc.encodingConfident) ...[
              AppIcon(AppIcons.question, size: 13, color: scheme.tertiary),
              const SizedBox(width: 3),
            ],
            Text(doc.format.encodingLabel),
          ],
        ),
      ),
    );
  }

  Widget _indent(AppLocalizations l10n, EditorDocument doc) {
    final current = doc.indent;
    final editable = doc.readOnly == null;
    return PopupMenuButton<IndentAction>(
      key: const ValueKey('status-indent'),
      tooltip: l10n.statusIndentTooltip,
      onSelected: onIndent,
      itemBuilder: (context) => [
        for (final style in const [
          IndentStyle.tabs(),
          IndentStyle.spaces(2),
          IndentStyle.spaces(4),
          IndentStyle.spaces(8),
        ])
          _checkItem<IndentAction>(
            UseIndent(style.useTabs ? IndentStyle.tabs(current.size) : style),
            style.useTabs ? l10n.indentUseTabs : l10n.indentUseSpaces(style.size),
            checked: style.useTabs ? current.useTabs : (!current.useTabs && current.size == style.size),
          ),
        const PopupMenuDivider(),
        _item<IndentAction>(ConvertIndent(IndentStyle.tabs(current.size)), l10n.indentConvertToTabs, enabled: editable),
        _item<IndentAction>(
          ConvertIndent(IndentStyle.spaces(current.size)),
          l10n.indentConvertToSpaces,
          enabled: editable,
        ),
      ],
      child: _Cell(child: Text(current.useTabs ? l10n.statusIndentTabs : l10n.statusIndentSpaces(current.size))),
    );
  }

  Widget _lineEnding(AppLocalizations l10n, EditorDocument doc, ColorScheme scheme) {
    return PopupMenuButton<LineEnding>(
      tooltip: doc.mixedLineEndings
          ? l10n.statusMixedLineEndings(doc.format.lineEnding.label)
          : l10n.statusLineEndingTooltip,
      initialValue: doc.format.lineEnding,
      onSelected: onLineEnding,
      itemBuilder: (context) => [
        for (final e in LineEnding.values) _checkItem(e, e.label, checked: e == doc.format.lineEnding),
      ],
      child: _Cell(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (doc.mixedLineEndings) ...[
              AppIcon(AppIcons.warning, size: 13, color: scheme.tertiary),
              const SizedBox(width: 3),
            ],
            Text(doc.format.lineEnding.label),
          ],
        ),
      ),
    );
  }

  String _readOnlyReason(AppLocalizations l10n, ReadOnlyReason r) => switch (r) {
    ReadOnlyReason.binary => l10n.readOnlyBinary,
    ReadOnlyReason.undecodable => l10n.readOnlyUndecodable,
    ReadOnlyReason.lineTooLong => l10n.readOnlyLineTooLong,
    ReadOnlyReason.tooLarge => l10n.readOnlyTooLarge,
    ReadOnlyReason.noPermission => l10n.readOnlyNoPermission,
    ReadOnlyReason.locked => l10n.readOnlyLocked,
    // 그림 문서에는 상태 줄이 없다.
    ReadOnlyReason.image => l10n.imageReadOnly,
  };
}

// 상태 줄 메뉴 항목. CheckedPopupMenuItem 은 안에 ListTile 이 있어 height 를 줘도 한 줄이 48px 아래로 줄지 않는다.
// 긴 메뉴(언어 37개)가 화면을 넘지 않게 28px 짜리 항목을 직접 만든다.
const _menuItemHeight = 28.0;
const _menuPadding = EdgeInsets.symmetric(horizontal: 12);

PopupMenuItem<T> _item<T>(T value, String label, {bool enabled = true}) => PopupMenuItem<T>(
  value: value,
  enabled: enabled,
  height: _menuItemHeight,
  padding: _menuPadding,
  child: Text(label, style: const TextStyle(fontSize: 13)),
);

/// 고른 항목 앞에 체크 표시. 고르지 않은 항목도 같은 폭을 비워 글자가 한 줄로 맞는다.
PopupMenuItem<T> _checkItem<T>(T value, String label, {required bool checked}) => PopupMenuItem<T>(
  value: value,
  height: _menuItemHeight,
  padding: _menuPadding,
  child: Row(
    children: [
      SizedBox(width: 22, child: checked ? const AppIcon(AppIcons.check, size: 16) : null),
      Text(label, style: const TextStyle(fontSize: 13)),
    ],
  ),
);

/// 고를 수 없는 구역 제목.
PopupMenuItem<T> _header<T>(String label) => PopupMenuItem<T>(
  enabled: false,
  height: 24,
  padding: _menuPadding,
  child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
);

/// 선택한 (줄 수, 글자 수). 줄바꿈도 한 글자로 센다. 선택한 줄만 돈다. 선택 안에 접힌 줄이 있으면 그 줄도 센다.
(int, int) selectionSize(CodeLineEditingController c) {
  final s = c.selection;
  var (startLine, startCol, endLine, endCol) = (s.baseIndex, s.baseOffset, s.extentIndex, s.extentOffset);
  if (startLine > endLine || (startLine == endLine && startCol > endCol)) {
    (startLine, startCol, endLine, endCol) = (endLine, endCol, startLine, startCol);
  }
  if (startLine == endLine) return (endCol == startCol ? 0 : 1, endCol - startCol);
  final lines = c.codeLines;
  // 줄 하나와 그 아래 접힌 줄들의 글자 + 줄바꿈 (from 열부터).
  int tail(int i, int from) => lines[i].charCount - from + lines[i].lineCount;
  var chars = tail(startLine, startCol);
  for (var i = startLine + 1; i < endLine; i++) {
    chars += tail(i, 0);
  }
  chars += endCol;
  return (realLineOf(lines, endLine) - realLineOf(lines, startLine) + 1, chars);
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    child: Center(child: child),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {super.key, required this.tooltip, this.onTap});

  final String text;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final badge = Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: scheme.tertiaryContainer, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(color: scheme.onTertiaryContainer, fontSize: 11)),
    );
    return Tooltip(
      message: tooltip,
      child: onTap == null ? badge : InkWell(onTap: onTap, child: badge),
    );
  }
}
