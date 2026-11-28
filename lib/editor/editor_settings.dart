// 편집기 설정: 색 테마(V-06)와 글자 배율(V-04). 글꼴·줄 간격(V-05)도 여기에 더한다.
// 배율 부분은 daylight-taskbench lib/editor/editor_zoom.dart 의 EditorZoom 을 옮겼다 (범위·단계·저장 방식 같음).
// 템플릿의 AppSettings(외형·언어)와 나눠, 템플릿 파일을 앱 고유 값으로 채우지 않는다.

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'editor_theme.dart';

class EditorSettings extends ChangeNotifier {
  EditorSettings._(this._prefs, this._colorTheme, this._zoom);

  static const colorThemeKey = 'editor_color_theme';
  static const zoomKey = 'editor_zoom';
  static const minZoom = 0.6;
  static const maxZoom = 3.0;
  static const zoomStep = 0.1;

  final SharedPreferences _prefs;
  EditorColorTheme _colorTheme;
  double _zoom;

  static Future<EditorSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final zoom = prefs.getDouble(zoomKey);
    return EditorSettings._(
      prefs,
      EditorColorTheme.byName(prefs.getString(colorThemeKey)),
      zoom == null ? 1 : _round(zoom),
    );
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
