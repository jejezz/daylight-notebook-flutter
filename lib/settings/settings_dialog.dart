// From jejezz/application-release-templates common/ @ conventions-v2.
//
// 설정 창 (conventions/settings-screen.md, settings.md) — 데스크톱 전용 앱의 `AlertDialog` 구조.
// 구역 목록과 내용을 두고, 바꾼 값은 확인 버튼 없이 바로 적용·저장한다.
// "외형"이 항상 첫 구역이고 항목 순서는 모드 → 색 구성 → 언어로 고정이다. 앱 고유 구역
// (서비스별 설정 등)은 [SettingsSection]에 더한다.
// [Daylight Notebook] "편집기" 구역(색 테마, 글꼴·줄 간격·합자)을 더했다.

import '../core/platform/system_fonts.dart';
import '../core/text/indent.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../editor/editor_fonts.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../l10n/app_localizations.dart';
import 'settings_menus.dart';
import '../theme/app_icons.dart';
import '../theme/dialog_body.dart';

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

    final body = wide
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
          );
    // [Daylight Notebook] 내용이 길어 스크롤되므로 닫기 줄 위에 창 너비의 선을 긋는다 (DialogBody).
    final left = wide ? 0.0 : 24.0;
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      title: Text(l10n.settingsTitle),
      contentPadding: const EdgeInsets.only(top: 8),
      actionsPadding: DialogBody.actionsPadding,
      content: SizedBox(
        width: width + left + 24,
        height: height,
        child: DialogBody(
          padding: EdgeInsets.only(left: left, right: 24),
          child: body,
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

/// 편집기 구역: 색 테마(V-06), 글꼴(V-05), 보기 선택.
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
        _ThemeChips(settings: settings, themes: const [EditorColorTheme.app]),
        for (final (label, brightness) in [
          (l10n.settingsEditorThemeLight, Brightness.light),
          (l10n.settingsEditorThemeDark, Brightness.dark),
        ]) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          _ThemeChips(
            settings: settings,
            themes: [
              for (final t in EditorColorTheme.values)
                if (t.brightness == brightness) t,
            ],
          ),
        ],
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
          key: const ValueKey('editor-auto-save'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.settingsAutoSave),
          subtitle: Text(l10n.settingsAutoSaveHelp),
          value: settings.autoSave,
          onChanged: settings.setAutoSave,
        ),
        SwitchListTile(
          key: const ValueKey('editor-word-wrap'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(l10n.menuWordWrap),
          value: settings.wordWrap,
          onChanged: settings.setWordWrap,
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

/// 색 테마 칩 한 묶음. 칩마다 그 테마의 배경과 글자색 견본을 보인다.
class _ThemeChips extends StatelessWidget {
  const _ThemeChips({required this.settings, required this.themes});

  final EditorSettings settings;
  final List<EditorColorTheme> themes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final theme in themes)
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
    );
  }
}

/// 글꼴 칸 (V-05): 누르면 설치된 글꼴 목록([_FontPicker])에서 고른다. 고정폭이 아닌 글꼴도 고를 수 있고, 고정폭
/// 글꼴에는 표를 붙인다. 목록을 읽지 못하면 이름을 직접 적는다.
class _FontField extends StatefulWidget {
  const _FontField({required this.settings});

  final EditorSettings settings;

  @override
  State<_FontField> createState() => _FontFieldState();
}

class _FontFieldState extends State<_FontField> {
  /// 목록이 없을 때 이름을 적는 칸.
  late final _text = TextEditingController(text: widget.settings.font.family ?? '');

  /// null 이면 읽는 중.
  List<SystemFont>? _fonts;

  @override
  void initState() {
    super.initState();
    loadSystemFonts().then((fonts) {
      if (mounted) setState(() => _fonts = fonts);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// 지금 고른 글꼴 (설치돼 있으면).
  SystemFont? get _current {
    final family = widget.settings.font.family;
    if (family == null) return null;
    for (final f in _fonts ?? const <SystemFont>[]) {
      if (f.isNamed(family)) return f;
    }
    return null;
  }

  Future<void> _pick() async {
    final picked = await showDialog<SystemFont>(
      context: context,
      builder: (_) => _FontPicker(fonts: _fonts!, selected: _current),
    );
    if (picked != null) widget.settings.setFontFamily(picked.family);
  }

  Widget _typed(AppLocalizations l10n) => TextField(
    key: const ValueKey('editor-font-field'),
    controller: _text,
    decoration: InputDecoration(isDense: true, hintText: l10n.settingsEditorFontHint),
    onSubmitted: widget.settings.setFontFamily,
    onTapOutside: (_) {
      FocusManager.instance.primaryFocus?.unfocus();
      widget.settings.setFontFamily(_text.text);
    },
  );

  Widget _chooser(AppLocalizations l10n, ThemeData theme) {
    final current = _current;
    final name = current?.name ?? widget.settings.font.family;
    return InkWell(
      key: const ValueKey('editor-font-field'),
      borderRadius: BorderRadius.circular(8),
      onTap: _fonts == null ? null : _pick,
      child: InputDecorator(
        decoration: const InputDecoration(isDense: true),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name ?? l10n.settingsEditorFontHint,
                key: const ValueKey('editor-font-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: name == null ? TextStyle(color: theme.colorScheme.onSurfaceVariant) : null,
              ),
            ),
            if (current?.mono ?? false) const _MonoTag(),
            const SizedBox(width: 8),
            AppIcon(AppIcons.caretDown, size: 16, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final family = widget.settings.font.family;
    final fonts = _fonts;
    final typed = fonts != null && fonts.isEmpty;
    final missing = family != null && fonts != null && (typed ? !isFontInstalled(family) : _current == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: typed ? _typed(l10n) : _chooser(l10n, theme)),
            const SizedBox(width: 8),
            TextButton(
              onPressed: family == null
                  ? null
                  : () {
                      _text.clear();
                      widget.settings.setFontFamily(null);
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
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }
}

/// 고정폭 글꼴에 붙이는 표.
class _MonoTag extends StatelessWidget {
  const _MonoTag({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        AppLocalizations.of(context).settingsEditorFontMono,
        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// 글꼴 고르기 창: 위 칸에 적어 거르고, 누르거나 ↑↓ 와 Enter 로 고른다. 이름은 그 글꼴 모양으로 (기호 글꼴은 앱
/// 글꼴로). 보이는 줄만 만든다 — 글꼴이 수백 개여도 여는 데 시간이 들지 않는다.
class _FontPicker extends StatefulWidget {
  const _FontPicker({required this.fonts, this.selected});

  final List<SystemFont> fonts;
  final SystemFont? selected;

  @override
  State<_FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<_FontPicker> {
  static const _rowExtent = 36.0;

  final _query = TextEditingController();
  late List<SystemFont> _shown = widget.fonts;
  late int _highlighted = math.max(0, widget.fonts.indexWhere((f) => f.family == widget.selected?.family));

  /// 열 때 지금 글꼴이 위에서 몇 줄 아래 보이게.
  late final _scroll = ScrollController(initialScrollOffset: math.max(0, _highlighted - 3) * _rowExtent);

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String value) {
    final q = value.trim().toLowerCase();
    setState(() {
      _shown = q.isEmpty
          ? widget.fonts
          : [
              for (final f in widget.fonts)
                if (f.name.toLowerCase().contains(q) || f.family.toLowerCase().contains(q)) f,
            ];
      _highlighted = 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _move(int by) {
    if (_shown.isEmpty) return;
    setState(() => _highlighted = (_highlighted + by).clamp(0, _shown.length - 1));
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final top = _highlighted * _rowExtent;
    if (top < p.pixels) {
      _scroll.jumpTo(top);
    } else if (top + _rowExtent > p.pixels + p.viewportDimension) {
      _scroll.jumpTo(top + _rowExtent - p.viewportDimension);
    }
  }

  void _choose(SystemFont font) => Navigator.pop(context, font);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      title: Text(l10n.settingsEditorFont),
      contentPadding: const EdgeInsets.only(top: 8),
      actionsPadding: DialogBody.actionsPadding,
      content: SizedBox(
        width: math.min(432.0, screen.width - 32),
        height: (screen.height - 32 - 150).clamp(160.0, 440.0),
        child: DialogBody(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
          children: [
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
              },
              child: TextField(
                key: const ValueKey('editor-font-search'),
                controller: _query,
                autofocus: true,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.settingsEditorFontSearch,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(8),
                    child: AppIcon(AppIcons.magnifyingGlass, size: 18),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                ),
                onChanged: _filter,
                onSubmitted: (_) {
                  if (_shown.isNotEmpty) _choose(_shown[_highlighted]);
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _shown.isEmpty
                  ? Center(child: Text(l10n.settingsEditorFontNone))
                  : Material(
                      type: MaterialType.transparency,
                      child: ListView.builder(
                        key: const ValueKey('editor-font-list'),
                        controller: _scroll,
                        itemExtent: _rowExtent,
                        itemCount: _shown.length,
                        itemBuilder: (context, i) {
                          final font = _shown[i];
                          final selected = font.family == widget.selected?.family;
                          return InkWell(
                            key: ValueKey('editor-font-${font.family}'),
                            onTap: () => _choose(font),
                            child: Container(
                              color: i == _highlighted ? scheme.primary.withValues(alpha: 0.12) : null,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: selected
                                        ? AppIcon(AppIcons.check, size: 16, color: scheme.primary)
                                        : null,
                                  ),
                                  Expanded(
                                    child: Text(
                                      font.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontFamily: font.symbol ? null : font.family),
                                    ),
                                  ),
                                  if (font.mono) _MonoTag(key: ValueKey('editor-font-mono-${font.family}')),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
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
