// 편집기 설정. 지금은 색 테마 하나 (V-06). 글꼴·크기·줄 간격(V-04, V-05)도 여기에 더한다.
// 템플릿의 AppSettings(외형·언어)와 나눠, 템플릿 파일을 앱 고유 값으로 채우지 않는다.

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'editor_theme.dart';

class EditorSettings extends ChangeNotifier {
  EditorSettings._(this._prefs, this._colorTheme);

  static const colorThemeKey = 'editor_color_theme';

  final SharedPreferences _prefs;
  EditorColorTheme _colorTheme;

  static Future<EditorSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return EditorSettings._(prefs, EditorColorTheme.byName(prefs.getString(colorThemeKey)));
  }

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
}
