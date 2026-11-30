// From jejezz/application-release-templates common/ @ conventions-v2.
//
// 설정 창 (conventions/settings-screen.md, settings.md) — 데스크톱 전용 앱의 `AlertDialog` 구조.
// 구역 목록과 내용을 두고, 바꾼 값은 확인 버튼 없이 바로 적용·저장한다.
// "외형"이 항상 첫 구역이고 항목 순서는 모드 → 색 구성 → 언어로 고정이다. 앱 고유 구역
// (서비스별 설정 등)은 [SettingsSection]에 더한다.
// [Daylight Notebook] "편집기" 구역(색 테마, 글꼴·줄 간격·합자)을 더했다.

import '../core/text/indent.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../editor/editor_fonts.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import 'settings_menus.dart';
import '../theme/app_icons.dart';

enum SettingsSection {
  appearance(AppIcons.palette),
  editor(AppIcons.code);

  const SettingsSection(this.icon);

  final DuotoneIcon icon;

  String label(AppLocalizations l10n) => switch (this) {
        appearance => l10n.settingsSectionAppearance,
        editor => l10n.settingsSectionEditor,
      };
}

Future<void> showSettingsDialog(BuildContext context, {SettingsSection initial = SettingsSection.appearance}) {
  return showDialog<void>(context: context, builder: (_) => SettingsDialog(initial: initial));
}

/// 이 너비(대화상자 안쪽) 이상이면 왼쪽 구역 목록, 미만이면 위쪽 칩 한 줄 (settings.md "크기와 도킹한 창").
const _wideBreakpoint = 560.0;

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key, this.initial = SettingsSection.appearance});

  final SettingsSection initial;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late SettingsSection _section = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screen = MediaQuery.sizeOf(context);
    // 앱 창보다 커질 수 없다: 바깥 여백 16 + 제목 줄과 닫기 줄(약 150)을 뺀 만큼만 쓴다.
    final width = math.min(640.0, screen.width - 32);
    final height = (screen.height - 32 - 150).clamp(160.0, 380.0);
    final wide = width >= _wideBreakpoint;
    final content = SingleChildScrollView(
      padding: EdgeInsets.only(left: wide ? 16 : 0, bottom: 16),
      child: switch (_section) {
        SettingsSection.appearance => const _AppearanceSection(),
        SettingsSection.editor => const _EditorSection(),
      },
    );

    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      title: Text(l10n.settingsTitle),
      contentPadding: EdgeInsets.fromLTRB(wide ? 0 : 24, 8, 24, 0),
      content: SizedBox(
        width: width,
        height: height,
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 160,
                    child: ListView(
                      children: [
                        for (final s in SettingsSection.values)
                          _SectionTile(
                            selected: s == _section,
                            icon: s.icon,
                            label: s.label(l10n),
                            onTap: () => setState(() => _section = s),
                          ),
                      ],
                    ),
                  ),
                  const VerticalDivider(),
                  Expanded(child: content),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in SettingsSection.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: s == _section,
                              showCheckmark: false,
                              avatar: AppIcon(s.icon, size: 16),
                              label: Text(s.label(l10n)),
                              onSelected: (_) => setState(() => _section = s),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(child: content),
                ],
              ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.first = false});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: first ? 4 : 16, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// 고른 구역은 배경을 채우는 대신 왼쪽에 굵은 선(3px, primary)을 그어 표시한다 — 고대비에서도 글자가 읽힌다.
class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.selected, required this.icon, required this.label, required this.onTap});

  final bool selected;
  final DuotoneIcon icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          // 선택 안 된 줄도 같은 폭을 비워 둬서, 고를 때 글자가 옆으로 밀리지 않게 한다.
          border: Border(left: BorderSide(width: 3, color: selected ? scheme.primary : Colors.transparent)),
        ),
        child: Row(
          children: [
            AppIcon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: TextStyle(color: selected ? scheme.onSurface : color))),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.settingsMode, first: true),
        const ModeSegmentedButton(),
        _Heading(l10n.settingsPalette),
        const AccentPaletteChips(),
        _Heading(l10n.settingsLanguage),
        const LanguageSegmentedButton(),
      ],
    );
  }
}

/// 편집기 색 테마 (V-06). 칩마다 그 테마의 배경과 글자색 견본을 보인다.
class _EditorSection extends StatelessWidget {
  const _EditorSection();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = EditorSettingsScope.maybeOf(context);
    if (settings == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.settingsEditorColorTheme, first: true),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final theme in EditorColorTheme.values)
              Builder(
                builder: (context) {
                  final colors = EditorColors.of(context, theme);
                  final keyword = colors.highlight['keyword']?.color ?? colors.text;
                  return ChoiceChip(
                    key: ValueKey('editor-theme-${theme.name}'),
                    selected: settings.colorTheme == theme,
                    showCheckmark: false,
                    avatar: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: keyword, shape: BoxShape.circle),
                      ),
                    ),
                    label: Text(theme == EditorColorTheme.app ? l10n.editorThemeApp : theme.label),
                    onSelected: (_) => settings.setColorTheme(theme),
                  );
                },
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.settingsEditorColorThemeHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        _Heading(l10n.settingsEditorFont),
        _FontField(settings: settings),
        _Heading(l10n.settingsEditorLineHeight),
        Row(
          children: [
            Expanded(
              child: Slider(
                key: const ValueKey('editor-line-height'),
                value: settings.font.lineHeight,
                min: EditorFont.minLineHeight,
                max: EditorFont.maxLineHeight,
                divisions: 10,
                label: settings.font.lineHeight.toStringAsFixed(1),
                onChanged: settings.setLineHeight,
              ),
            ),
            SizedBox(width: 32, child: Text(settings.font.lineHeight.toStringAsFixed(1))),
          ],
        ),
        SwitchListTile(
          key: const ValueKey('editor-ligatures'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.settingsEditorLigatures),
          value: settings.font.ligatures,
          onChanged: settings.setLigatures,
        ),
        SwitchListTile(
          key: const ValueKey('editor-word-completion'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.settingsWordCompletion),
          subtitle: Text(l10n.settingsWordCompletionHelp),
          value: settings.wordCompletion,
          onChanged: settings.setWordCompletion,
        ),
        SwitchListTile(
          key: const ValueKey('editor-show-whitespace'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.menuShowWhitespace),
          value: settings.showWhitespace,
          onChanged: settings.setShowWhitespace,
        ),
        SwitchListTile(
          key: const ValueKey('editor-show-line-ends'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.menuShowLineEnds),
          value: settings.showLineEnds,
          onChanged: settings.setShowLineEnds,
        ),
        _Heading(l10n.settingsDefaultIndent),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in const [
              IndentStyle.tabs(),
              IndentStyle.spaces(2),
              IndentStyle.spaces(4),
              IndentStyle.spaces(8),
            ])
              ChoiceChip(
                key: ValueKey('editor-indent-${style.encode()}'),
                selected: settings.defaultIndent == style,
                showCheckmark: false,
                label: Text(style.useTabs ? l10n.statusIndentTabs : l10n.statusIndentSpaces(style.size)),
                onSelected: (_) => settings.setDefaultIndent(style),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.settingsDefaultIndentHelp,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        _Heading(l10n.settingsEditorPreview),
        _EditorPreview(settings: settings),
      ],
    );
  }
}

/// 글꼴 이름 칸. 이 OS 에서 흔한 고정폭 글꼴을 제안하고, 직접 적을 수도 있다. 없는 글꼴이면 경고를 보인다.
class _FontField extends StatefulWidget {
  const _FontField({required this.settings});

  final EditorSettings settings;

  @override
  State<_FontField> createState() => _FontFieldState();
}

class _FontFieldState extends State<_FontField> {
  late final _text = TextEditingController(text: widget.settings.font.family ?? '');
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _apply(String value) => widget.settings.setFontFamily(value);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final family = widget.settings.font.family;
    final missing = family != null && !isFontInstalled(family);
    final suggestions = suggestedEditorFonts();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: RawAutocomplete<String>(
                textEditingController: _text,
                focusNode: _focus,
                optionsBuilder: (value) {
                  final q = value.text.trim().toLowerCase();
                  // 비었거나 이미 고른 이름이면 전부 보여 준다: 다른 글꼴로 바꾸려고 칸을 비울 필요가 없다.
                  if (q.isEmpty || suggestions.any((f) => f.toLowerCase() == q)) return suggestions;
                  return suggestions.where((f) => f.toLowerCase().contains(q));
                },
                onSelected: _apply,
                fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
                  key: const ValueKey('editor-font-field'),
                  controller: controller,
                  focusNode: focusNode,
                  decoration: InputDecoration(isDense: true, hintText: l10n.settingsEditorFontHint),
                  onSubmitted: (value) {
                    onSubmit();
                    _apply(value);
                  },
                  onTapOutside: (_) {
                    focusNode.unfocus();
                    _apply(controller.text);
                  },
                ),
                optionsViewBuilder: (context, onSelected, options) => Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220, maxWidth: 280),
                      child: ListView(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        children: [
                          for (final option in options)
                            ListTile(
                              dense: true,
                              title: Text(option, style: TextStyle(fontFamily: option)),
                              onTap: () => onSelected(option),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: family == null
                  ? null
                  : () {
                      _text.clear();
                      _apply('');
                    },
              child: Text(l10n.settingsEditorFontDefault),
            ),
          ],
        ),
        if (missing)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.settingsEditorFontMissing(family),
              key: const ValueKey('editor-font-missing'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}

/// 고른 색 테마·글꼴·줄 간격·합자로 짧은 코드를 그려 보인다.
class _EditorPreview extends StatelessWidget {
  const _EditorPreview({required this.settings});

  final EditorSettings settings;

  @override
  Widget build(BuildContext context) {
    final colors = EditorColors.of(context, settings.colorTheme);
    final base = editorTextStyle(1, settings.font).copyWith(color: colors.text);
    TextStyle token(String name) => base.merge(colors.highlight[name]).copyWith(fontFamily: base.fontFamily);
    return Container(
      key: const ValueKey('editor-preview'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            TextSpan(text: 'if', style: token('keyword')),
            const TextSpan(text: ' (count != 0 && name => '),
            TextSpan(text: "'한글 0O1lI'", style: token('string')),
            const TextSpan(text: ') {\n  '),
            TextSpan(text: '// 주석 comment', style: token('comment')),
            const TextSpan(text: '\n  total += '),
            TextSpan(text: '42', style: token('number')),
            const TextSpan(text: ';\n}'),
          ],
        ),
      ),
    );
  }
}
