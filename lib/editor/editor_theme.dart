// 편집기 색 테마 (FEATURES.md V-06) 와 편집기 모양.
//
// "앱 색 따르기"는 지금 앱 테마(ColorScheme)에서 색을 고른다 — daylight-taskbench lib/editor/editor_theme.dart 의
// highlightTheme 을 옮겼다. 달라진 곳: Taskbench 의 TaskbenchStyle(성공·경고색) 대신 AppColors 를 쓴다.
// 나머지는 re_highlight 에 들어 있는 highlight.js 테마다. 고른 테마는 외형의 모드(라이트·다크)와 상관없이 그 색으로
// 보인다 — 라이트·다크 짝이 있는 테마도 따로 고른다 (편집기만 어둡게 쓰는 사람이 많다). 모드를 따르는 것은 "앱 색 따르기"뿐이다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/a11y-dark.dart';
import 'package:re_highlight/styles/a11y-light.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';
import 'package:re_highlight/styles/github-dark.dart';
import 'package:re_highlight/styles/github.dart';
import 'package:re_highlight/styles/monokai-sublime.dart';
import 'package:re_highlight/styles/night-owl.dart';
import 'package:re_highlight/styles/nord.dart';
import 'package:re_highlight/styles/stackoverflow-dark.dart';
import 'package:re_highlight/styles/stackoverflow-light.dart';
import 'package:re_highlight/styles/tokyo-night-dark.dart';
import 'package:re_highlight/styles/tokyo-night-light.dart';
import 'package:re_highlight/styles/vs.dart';
import 'package:re_highlight/styles/vs2015.dart';

import '../theme/app_theme.dart';
import 'file_language.dart';

enum EditorColorTheme {
  app('App', null, null),
  githubLight('GitHub', githubTheme, Brightness.light),
  atomOneLight('Atom One', atomOneLightTheme, Brightness.light),
  visualStudioLight('Visual Studio', vsTheme, Brightness.light),
  tokyoNightLight('Tokyo Night', tokyoNightLightTheme, Brightness.light),
  stackOverflowLight('Stack Overflow', stackoverflowLightTheme, Brightness.light),
  accessibleLight('A11y', a11YLightTheme, Brightness.light),
  githubDark('GitHub', githubDarkTheme, Brightness.dark),
  atomOneDark('Atom One', atomOneDarkTheme, Brightness.dark),
  visualStudioDark('VS 2015', vs2015Theme, Brightness.dark),
  tokyoNightDark('Tokyo Night', tokyoNightDarkTheme, Brightness.dark),
  stackOverflowDark('Stack Overflow', stackoverflowDarkTheme, Brightness.dark),
  accessibleDark('A11y', a11YDarkTheme, Brightness.dark),
  monokai('Monokai', monokaiSublimeTheme, Brightness.dark),
  nord('Nord', nordTheme, Brightness.dark),
  nightOwl('Night Owl', nightOwlTheme, Brightness.dark);

  const EditorColorTheme(this.label, this.style, this.brightness);

  /// 테마 이름 (고유 이름이라 번역하지 않는다. "앱 색 따르기"만 화면이 번역한다). 밝고 어두운 것은 설정 창이 묶어 보인다.
  final String label;

  /// highlight.js 테마. [app] 이면 null (앱 색에서 만든다).
  final Map<String, TextStyle>? style;

  /// 이 테마의 밝기. [app] 이면 null (외형의 모드를 따른다).
  final Brightness? brightness;

  /// 예전에는 짝 테마를 이름 하나로 저장하고 모드에 따라 골랐다.
  static const _paired = {
    'github': (githubLight, githubDark),
    'atomOne': (atomOneLight, atomOneDark),
    'visualStudio': (visualStudioLight, visualStudioDark),
    'tokyoNight': (tokyoNightLight, tokyoNightDark),
    'stackOverflow': (stackOverflowLight, stackOverflowDark),
    'accessible': (accessibleLight, accessibleDark),
  };

  /// 저장된 이름으로 찾는다. 모르는 이름이면 [app]. 예전의 짝 이름이면 [legacy] 밝기의 것 (그때 보이던 색).
  static EditorColorTheme byName(String? name, {Brightness legacy = Brightness.light}) {
    if (_paired[name] case final pair?) return legacy == Brightness.dark ? pair.$2 : pair.$1;
    return values.asNameMap()[name] ?? app;
  }
}

/// 편집기 한 화면의 색.
class EditorColors {
  const EditorColors({
    required this.background,
    required this.text,
    required this.lineNumber,
    required this.lineNumberFocused,
    required this.selection,
    required this.cursor,
    required this.cursorLine,
    required this.highlight,
  });

  final Color background;
  final Color text;
  final Color lineNumber;
  final Color lineNumberFocused;
  final Color selection;
  final Color cursor;
  final Color cursorLine;
  final Map<String, TextStyle> highlight;

  /// 줄 번호 칸 배경: 편집기 배경을 글자색 쪽으로 조금 옮긴 색 — 어두운 테마에서는 조금 밝게, 밝은 테마에서는 조금 어둡게.
  Color get gutterBackground => Color.lerp(background, text, 0.07)!;

  /// 줄 번호 칸과 글 사이의 가는 경계선.
  Color get gutterBorder => text.withValues(alpha: 0.16);

  /// 들여쓰기 안내선의 깊이별 색: 지금 테마의 강조 색들 (V-08).
  List<Color> get guideColors {
    final picked = <Color>[];
    for (final name in const ['keyword', 'title', 'string', 'number', 'attr', 'type', 'built_in']) {
      final c = highlight[name]?.color;
      if (c != null && !picked.contains(c)) picked.add(c);
    }
    return picked.isEmpty ? [lineNumber] : picked;
  }

  /// 빈칸 하나의 폭 (들여쓰기 안내선 간격). 고정폭이 아닌 글꼴에서도 들여쓴 곳에 선이 오게 글자가 아니라 빈칸을 잰다.
  static double spaceWidthOf(TextStyle style) {
    double widthOf(String text) {
      final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    return (widthOf('0${' ' * 10}0') - widthOf('00')) / 10;
  }

  factory EditorColors.of(BuildContext context, EditorColorTheme theme) {
    final scheme = Theme.of(context).colorScheme;
    final style = theme.style;
    if (style == null) {
      return EditorColors(
        background: scheme.surface,
        text: scheme.onSurface,
        lineNumber: scheme.onSurfaceVariant.withValues(alpha: 0.6),
        lineNumberFocused: scheme.onSurface,
        selection: scheme.primary.withValues(alpha: 0.28),
        cursor: scheme.primary,
        cursorLine: scheme.primary.withValues(alpha: 0.07),
        highlight: _appHighlight(scheme),
      );
    }
    final root = style['root'];
    final background = root?.backgroundColor ?? scheme.surface;
    final text = root?.color ?? scheme.onSurface;
    // 테마가 정하지 않는 색은 글자색에서 만든다: 배경과 늘 대비가 맞는다.
    final keyword = style['keyword']?.color ?? text;
    return EditorColors(
      background: background,
      text: text,
      lineNumber: text.withValues(alpha: 0.4),
      lineNumberFocused: text,
      selection: keyword.withValues(alpha: 0.3),
      cursor: text,
      cursorLine: text.withValues(alpha: 0.06),
      highlight: style,
    );
  }

  /// 판별된 언어로 편집기 모양을 만든다. [highlightOn] 이 false 면(아주 긴 줄) 강조하지 않는다 —
  /// 강조 규칙을 넘기지 않으면 편집기는 글 전체를 만들지도 않는다 (PLAN.md §3.2 P2).
  /// [highlightWindowAbove] 줄이 넘는 문서는 보이는 줄 앞뒤 [highlightWindowLines] 줄만 강조한다 (포크 0.10.0+7).
  static const highlightWindowAbove = 20000;
  static const highlightWindowLines = 1500;

  CodeEditorStyle style({
    required FileLanguage language,
    required bool highlightOn,
    double zoom = 1,
    EditorFont editorFont = const EditorFont(),
  }) {
    final font = editorTextStyle(zoom, editorFont);
    final mode = highlightOn ? language.mode : null;
    return CodeEditorStyle(
      fontSize: font.fontSize,
      fontFamily: font.fontFamily,
      fontFamilyFallback: font.fontFamilyFallback,
      fontHeight: font.height,
      fontFeatures: font.fontFeatures,
      textColor: text,
      hintTextColor: lineNumber,
      backgroundColor: background,
      selectionColor: selection,
      cursorColor: cursor,
      cursorLineColor: cursorLine,
      chunkIndicatorColor: lineNumber,
      codeTheme: mode == null
          ? null
          : CodeHighlightTheme(
              languages: {language.id: CodeHighlightThemeMode(mode: mode)},
              theme: highlight,
              windowAbove: highlightWindowAbove,
              windowLines: highlightWindowLines,
            ),
    );
  }

  TextStyle lineNumberStyle({required bool focused, double zoom = 1, EditorFont font = const EditorFont()}) =>
      editorTextStyle(zoom, font).copyWith(color: focused ? lineNumberFocused : lineNumber);
}

/// 편집기 글꼴 설정 (V-05). 크기는 배율(V-04)로 바꾼다.
class EditorFont {
  const EditorFont({this.family, this.lineHeight = defaultLineHeight, this.ligatures = false});

  static const defaultLineHeight = 1.5;
  static const minLineHeight = 1.0;
  static const maxLineHeight = 2.0;

  /// 고른 글꼴. null 이면 기본 고정폭 글꼴 (AppFonts.mono: Menlo, SF Mono, Consolas …).
  final String? family;
  final double lineHeight;

  /// 합자(→, != 같은 글자 합치기). 기본은 끔: 편집기에서는 입력한 글자가 그대로 보이는 편이 낫다.
  final bool ligatures;

  /// 합자를 끌 때 쓰는 글꼴 기능. 포크의 CodeEditorStyle.fontFeatures 로 넘긴다 (daylight-editor-flutter PATCHES.md).
  List<FontFeature> get fontFeatures =>
      ligatures ? const [] : const [FontFeature.disable('liga'), FontFeature.disable('calt')];

  EditorFont copyWith({String? Function()? family, double? lineHeight, bool? ligatures}) => EditorFont(
    family: family == null ? this.family : family(),
    lineHeight: lineHeight ?? this.lineHeight,
    ligatures: ligatures ?? this.ligatures,
  );

  @override
  bool operator ==(Object other) =>
      other is EditorFont && other.family == family && other.lineHeight == lineHeight && other.ligatures == ligatures;

  @override
  int get hashCode => Object.hash(family, lineHeight, ligatures);
}

/// 편집기 본문 글꼴: 13 에 배율(V-04)을 곱하고, 고른 글꼴(V-05)이 없으면 기본 고정폭 글꼴로 넘어간다.
/// 한글처럼 고정폭 글꼴에 없는 글자는 OS 한글 글꼴(AppFonts.fallback)로 그린다.
TextStyle editorTextStyle([double zoom = 1, EditorFont font = const EditorFont()]) => AppFonts.mono.copyWith(
  fontFamily: font.family ?? AppFonts.mono.fontFamily,
  fontSize: 13 * zoom,
  height: font.lineHeight,
  fontFeatures: font.fontFeatures,
  fontFamilyFallback: [
    if (font.family != null) ?AppFonts.mono.fontFamily,
    ...AppFonts.mono.fontFamilyFallback!,
    ...AppFonts.fallback,
  ],
  letterSpacing: 0,
  wordSpacing: 0,
  fontWeight: FontWeight.w400,
  fontStyle: FontStyle.normal,
);

/// highlight.js 이름표 → 글자 모양. 색은 지금 앱 테마에서 고른다 (Taskbench highlightTheme).
Map<String, TextStyle> _appHighlight(ColorScheme scheme) {
  final dark = scheme.brightness == Brightness.dark;
  final base = scheme.onSurface;
  final comment = scheme.onSurfaceVariant;
  final keyword = scheme.tertiary;
  final string = dark ? AppColors.success : AppColors.successTextLight;
  final number = dark ? AppColors.warning : AppColors.warningTextLight;
  final classType = scheme.secondary;
  final title = scheme.primary;
  final meta = scheme.secondary;
  final attr = scheme.error;
  final builtIn = scheme.tertiary;
  final literal = scheme.primary;
  TextStyle c(Color color, {FontStyle? italic, FontWeight? weight}) =>
      TextStyle(color: color, fontStyle: italic, fontWeight: weight);
  return {
    'root': TextStyle(color: base),
    'comment': c(comment, italic: FontStyle.italic),
    'quote': c(comment),
    'doctag': c(keyword),
    'keyword': c(keyword),
    'formula': c(keyword),
    'section': c(title, weight: FontWeight.bold),
    'name': c(attr),
    'selector-tag': c(attr),
    'deletion': c(attr),
    'subst': c(base),
    'literal': c(literal),
    'string': c(string),
    'regexp': c(string),
    'addition': c(string),
    'attribute': c(string),
    'meta-string': c(string),
    'attr': c(attr),
    'variable': c(attr),
    'template-variable': c(attr),
    'type': c(classType),
    'selector-class': c(classType),
    'selector-attr': c(classType),
    'selector-pseudo': c(classType),
    'number': c(number),
    'symbol': c(meta),
    'bullet': c(meta),
    'link': c(meta),
    'meta': c(meta),
    'selector-id': c(meta),
    'title': c(title),
    'title.function_': c(title),
    'title.class_': c(classType),
    'class-title': c(classType),
    'built_in': c(builtIn),
    'emphasis': const TextStyle(fontStyle: FontStyle.italic),
    'strong': const TextStyle(fontWeight: FontWeight.bold),
  };
}
