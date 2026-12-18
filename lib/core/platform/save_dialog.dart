// 저장 창에 넘기는 "파일 형식"과, 돌아온 경로에 확장자를 채우는 규칙.
//
// 형식 목록을 넘기지 않으면 Windows 의 "파일 형식" 칸이 비고, "알려진 파일 형식의 확장명 숨기기"가 켜져 있으면
// 이름에서도 확장자가 보이지 않아 무슨 형식으로 저장되는지 알 수 없다. file_selector 는 기본 확장자를 정하지 않아,
// 이름만 새로 쓰면 확장자 없이 돌아온다 — 고른 형식의 확장자를 앱이 붙인다 (메모장과 같다).

import 'package:file_selector/file_selector.dart';

/// [name] 의 확장자 (점 없이). 없거나 점으로 시작하는 이름(`.gitignore`)이면 null.
String? saveExtensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return null;
  return name.substring(dot + 1).toLowerCase();
}

/// "모든 파일"(처음에 골라져 있다)과 제안하는 이름의 확장자 하나. 확장자가 없는 이름(`Makefile`)은 모든 파일만.
///
/// Windows 저장 창은 고른 형식이 한 확장자뿐이면 이름에 직접 쓴 다른 확장자(`a.md`)를 무시하고 그 확장자를 붙인다.
/// 그래서 처음에는 확장자를 가리지 않는 "모든 파일"을 골라 두어 다른 형식으로 저장할 수 있게 한다.
List<XTypeGroup> saveTypeGroups(
  String suggestedName, {
  required String textLabel,
  required String Function(String extension) otherLabel,
  required String allLabel,
}) {
  final extension = saveExtensionOf(suggestedName);
  return [
    XTypeGroup(label: allLabel),
    if (extension != null)
      XTypeGroup(label: extension == 'txt' ? textLabel : otherLabel(extension), extensions: [extension]),
  ];
}

/// [path] 의 파일 이름에 점이 하나도 없으면 확장자를 붙인다: 고른 형식의 것, 없으면(모든 파일) [suggestedName] 의 것.
String completeSavePath(String path, XTypeGroup? chosen, [String suggestedName = '']) {
  final extensions = chosen?.extensions;
  final extension = extensions != null && extensions.length == 1 ? extensions.single : saveExtensionOf(suggestedName);
  if (extension == null) return path;
  final name = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
  return name.contains('.') ? path : '$path.$extension';
}
