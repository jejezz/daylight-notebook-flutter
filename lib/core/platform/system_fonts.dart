// OS 에 설치된 글꼴 목록 (FEATURES.md V-05). Flutter 에는 이 목록이 없어 러너가 OS 의 글꼴 API 로 읽어 준다.
//
// - Windows: DirectWrite 시스템 글꼴 모음 — Flutter(Skia)가 글꼴을 찾는 곳과 같다 (windows/runner/system_fonts.cpp).
// - macOS: NSFontManager (macos/Runner/MainFlutterWindow.swift).
// - Linux: Pango 의 글꼴 모음 (linux/runner/system_fonts.cc).

import 'package:flutter/services.dart';

/// 설치된 글꼴 모음(family) 하나.
class SystemFont {
  const SystemFont(this.family, {String? name, this.mono = false, this.symbol = false}) : name = name ?? family;

  /// 글꼴을 고를 때 넘기는 이름 (`TextStyle.fontFamily`). 설정에도 이것을 남긴다.
  final String family;

  /// 보여 줄 이름. OS 언어의 이름이 있으면 그것 (예: "맑은 고딕").
  final String name;

  /// 고정폭 글꼴.
  final bool mono;

  /// 글자 대신 기호가 든 글꼴: 이름을 그 글꼴로 그리면 읽을 수 없다.
  final bool symbol;

  /// [value] (이름 두 가지 가운데 하나, 대소문자 무시)가 이 글꼴인지.
  bool isNamed(String value) {
    final v = value.toLowerCase();
    return family.toLowerCase() == v || name.toLowerCase() == v;
  }

  @override
  String toString() => 'SystemFont($family, $name${mono ? ', mono' : ''}${symbol ? ', symbol' : ''})';
}

const systemFontsChannel = MethodChannel('art.zoomon.daylightnotebook/fonts');

/// 설치된 글꼴, 보여 줄 이름 순. 읽지 못하면(시험, 러너에 없는 OS) 빈 목록.
Future<List<SystemFont>> loadSystemFonts() async {
  final List<Object?>? raw;
  try {
    raw = await systemFontsChannel.invokeListMethod<Object?>('list');
  } on MissingPluginException {
    return const [];
  } on PlatformException {
    return const [];
  }
  return parseSystemFonts(raw ?? const []);
}

/// 러너가 보낸 `{family, name?, mono?, symbol?}` 목록. 이름이 없는 것과 겹치는 것은 뺀다.
List<SystemFont> parseSystemFonts(List<Object?> raw) {
  final seen = <String>{};
  final fonts = <SystemFont>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final family = item['family'];
    if (family is! String || family.isEmpty || !seen.add(family.toLowerCase())) continue;
    final name = item['name'];
    fonts.add(
      SystemFont(
        family,
        name: name is String && name.isNotEmpty ? name : null,
        mono: item['mono'] == true,
        symbol: item['symbol'] == true,
      ),
    );
  }
  fonts.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return fonts;
}
