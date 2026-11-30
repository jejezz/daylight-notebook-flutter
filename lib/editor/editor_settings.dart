// 편집기 설정: 색 테마(V-06), 글자 배율(V-04), 글꼴·줄 간격·합자(V-05).
// 배율 부분은 daylight-taskbench lib/editor/editor_zoom.dart 의 EditorZoom 을 옮겼다 (범위·단계·저장 방식 같음).
// 템플릿의 AppSettings(외형·언어)와 나눠, 템플릿 파일을 앱 고유 값으로 채우지 않는다.

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/text/indent.dart';
import '../settings/app_settings.dart';
import 'editor_theme.dart';

class EditorSettings extends ChangeNotifier {
  EditorSettings._(
    this._prefs,
    this._colorTheme,
    this._zoom,
    this._font,
    this._defaultIndent,
    this._wordCompletion,
    this._showWhitespace,
    this._showLineEnds,
    this._wordWrap,
    this._autoSave,
  );

  static const colorThemeKey = 'editor_color_theme';
  static const zoomKey = 'editor_zoom';
  static const minZoom = 0.6;
  static const maxZoom = 3.0;
  static const zoomStep = 0.1;
  static const fontFamilyKey = 'editor_font_family';
  static const lineHeightKey = 'editor_line_height';
  static const ligaturesKey = 'editor_ligatures';
  static const indentKey = 'editor_indent';
  static const wordCompletionKey = 'editor_word_completion';
  static const showWhitespaceKey = 'editor_show_whitespace';
  static const showLineEndsKey = 'editor_show_line_ends';
  static const wordWrapKey = 'editor_word_wrap';
  static const autoSaveKey = 'editor_auto_save';

  final SharedPreferences _prefs;
  EditorColorTheme _colorTheme;
  double _zoom;
  EditorFont _font;
  IndentStyle _defaultIndent;
  bool _wordCompletion;
  bool _showWhitespace;
  bool _showLineEnds;
  bool _wordWrap;
  bool _autoSave;

  static Future<EditorSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final zoom = prefs.getDouble(zoomKey);
    return EditorSettings._(
      prefs,
      _loadColorTheme(prefs),
      zoom == null ? 1 : _round(zoom),
      EditorFont(
        family: _cleanFamily(prefs.getString(fontFamilyKey)),
        lineHeight: _roundHeight(prefs.getDouble(lineHeightKey) ?? EditorFont.defaultLineHeight),
        ligatures: prefs.getBool(ligaturesKey) ?? false,
      ),
      IndentStyle.decode(prefs.getString(indentKey)) ?? const IndentStyle.spaces(4),
      prefs.getBool(wordCompletionKey) ?? true,
      prefs.getBool(showWhitespaceKey) ?? false,
      prefs.getBool(showLineEndsKey) ?? false,
      prefs.getBool(wordWrapKey) ?? false,
      prefs.getBool(autoSaveKey) ?? false,
    );
  }

  /// 예전의 짝 테마 이름은 지금 모드에서 보이던 쪽으로 한 번 바꿔 저장한다 — 그 뒤로는 모드를 바꿔도 그대로다.
  static EditorColorTheme _loadColorTheme(SharedPreferences prefs) {
    final stored = prefs.getString(colorThemeKey);
    final legacy = switch (ThemeMode.values.asNameMap()[prefs.getString(AppSettings.themeModeKey)]) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      _ => PlatformDispatcher.instance.platformBrightness,
    };
    final theme = EditorColorTheme.byName(stored, legacy: legacy);
    if (stored != null && stored != theme.name) prefs.setString(colorThemeKey, theme.name).ignore();
    return theme;
  }

  /// 입력하면서 문서 안 낱말을 제안한다 (E-08).
  bool get wordCompletion => _wordCompletion;

  void setWordCompletion(bool on) {
    if (on == _wordCompletion) return;
    _wordCompletion = on;
    notifyListeners();
    _prefs.setBool(wordCompletionKey, on).ignore();
  }

  /// 창보다 긴 줄을 다음 줄로 넘겨 보인다 (V-03). 아주 긴 줄이 있는 문서는 늘 끈다.
  bool get wordWrap => _wordWrap;

  void setWordWrap(bool on) {
    if (on == _wordWrap) return;
    _wordWrap = on;
    notifyListeners();
    _prefs.setBool(wordWrapKey, on).ignore();
  }

  /// 파일이 있는 문서를 입력이 멈추면 저장한다 (F-12, auto_save.dart). 기본은 끔.
  bool get autoSave => _autoSave;

  void setAutoSave(bool on) {
    if (on == _autoSave) return;
    _autoSave = on;
    notifyListeners();
    _prefs.setBool(autoSaveKey, on).ignore();
  }

  /// 공백·탭을 점·화살표로 보인다 (V-09).
  bool get showWhitespace => _showWhitespace;

  void setShowWhitespace(bool on) {
    if (on == _showWhitespace) return;
    _showWhitespace = on;
    notifyListeners();
    _prefs.setBool(showWhitespaceKey, on).ignore();
  }

  /// 줄끝에 문서의 줄끝 이름(LF·CRLF·CR)을 보인다 (V-09).
  bool get showLineEnds => _showLineEnds;

  void setShowLineEnds(bool on) {
    if (on == _showLineEnds) return;
    _showLineEnds = on;
    notifyListeners();
    _prefs.setBool(showLineEndsKey, on).ignore();
  }

  /// 들여 쓴 줄이 없는 문서(새 문서 포함)의 들여쓰기 (E-05). 들여 쓴 파일은 그 파일의 것을 따른다.
  IndentStyle get defaultIndent => _defaultIndent;

  void setDefaultIndent(IndentStyle style) {
    if (style == _defaultIndent) return;
    _defaultIndent = style;
    notifyListeners();
    _prefs.setString(indentKey, style.encode()).ignore();
  }

  /// 편집기 글자 배율. 1.0 이 기본. 편집기 본문과 줄 번호에만 곱한다 (앱의 다른 글자는 그대로).
  double get zoom => _zoom;
  int get zoomPercent => (_zoom * 100).round();

  void zoomIn() => setValue(_zoom + zoomStep);
  void zoomOut() => setValue(_zoom - zoomStep);
  void resetZoom() => setValue(1);

  /// 범위 밖이면 가장 가까운 값으로 맞춘다.
  void setValue(double value) {
    final next = _round(value);
    if (next == _zoom) return;
    _zoom = next;
    notifyListeners();
    _prefs.setDouble(zoomKey, next).ignore();
  }

  /// 0.01 단위로 맞춘다 (부동소수 오차가 쌓이지 않게).
  static double _round(double v) => (v.clamp(minZoom, maxZoom) * 100).round() / 100;

  /// 편집기 글꼴·줄 간격·합자 (V-05).
  EditorFont get font => _font;

  /// null 이나 빈 이름이면 기본 고정폭 글꼴.
  void setFontFamily(String? family) {
    final next = _cleanFamily(family);
    if (next == _font.family) return;
    _font = _font.copyWith(family: () => next);
    notifyListeners();
    (next == null ? _prefs.remove(fontFamilyKey) : _prefs.setString(fontFamilyKey, next)).ignore();
  }

  void setLineHeight(double height) {
    final next = _roundHeight(height);
    if (next == _font.lineHeight) return;
    _font = _font.copyWith(lineHeight: next);
    notifyListeners();
    _prefs.setDouble(lineHeightKey, next).ignore();
  }

  void setLigatures(bool on) {
    if (on == _font.ligatures) return;
    _font = _font.copyWith(ligatures: on);
    notifyListeners();
    _prefs.setBool(ligaturesKey, on).ignore();
  }

  static String? _cleanFamily(String? family) {
    final t = family?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  static double _roundHeight(double v) =>
      (v.clamp(EditorFont.minLineHeight, EditorFont.maxLineHeight) * 10).round() / 10;

  EditorColorTheme get colorTheme => _colorTheme;

  Future<void> setColorTheme(EditorColorTheme theme) async {
    if (theme == _colorTheme) return;
    _colorTheme = theme;
    notifyListeners();
    await _prefs.setString(colorThemeKey, theme.name);
  }
}

class EditorSettingsScope extends InheritedNotifier<EditorSettings> {
  const EditorSettingsScope({super.key, required EditorSettings settings, required super.child})
    : super(notifier: settings);

  /// 없으면 null (시험에서 편집기만 띄울 때). 그때는 앱 색을 쓴다.
  static EditorSettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EditorSettingsScope>()?.notifier;

  /// 단축키·단추 처리처럼 build 밖에서 읽을 때 (다시 그리기를 구독하지 않는다).
  static EditorSettings? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EditorSettingsScope>()?.notifier;
}
