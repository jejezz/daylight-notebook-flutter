// 편집기 글꼴 고르기 도우미 (FEATURES.md V-05).
//
// Flutter 는 설치된 글꼴 목록을 주지 않는다. 그래서 OS 마다 흔한 고정폭 글꼴을 제안하고 이름을 직접 적을 수도 있게 한다.
// 적은 글꼴이 없으면 Flutter 는 조용히 다른 글꼴로 그리므로, [isFontInstalled] 로 그 글꼴이 실제로 쓰이는지 재서 알린다.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// 이 OS 에서 제안할 고정폭 글꼴. 앞쪽은 OS 기본, 뒤쪽은 따로 설치하는 개발용 글꼴(D2Coding 은 한글 고정폭).
List<String> suggestedEditorFonts({String? os}) {
  const common = ['JetBrains Mono', 'Fira Code', 'Cascadia Code', 'Source Code Pro', 'D2Coding', 'Courier New'];
  final platform = os ?? Platform.operatingSystem;
  final system = switch (platform) {
    'macos' => const ['Menlo', 'SF Mono', 'Monaco'],
    'windows' => const ['Consolas', 'Cascadia Mono', 'Lucida Console'],
    _ => const ['DejaVu Sans Mono', 'Noto Sans Mono', 'Liberation Mono', 'Ubuntu Mono'],
  };
  return [...system, ...common.where((f) => !system.contains(f))];
}

/// [family] 가 설치돼 있어 실제로 쓰이는지. 없는 글꼴 이름으로 그린 것과 글자 폭·높이가 모두 같으면 없다고 본다.
/// 고정폭 글꼴끼리도 글자 폭이 조금씩 달라 대개 가려진다. 틀릴 수 있으므로 경고로만 쓴다.
bool isFontInstalled(String family) {
  const sample = 'iiiWWW@@@mmm 0O1lI 한글';
  ui.Size measure(String f) {
    final painter = TextPainter(
      text: TextSpan(
        text: sample,
        style: TextStyle(fontFamily: f, fontSize: 40, fontFamilyFallback: const ['Daylight-NoSuchFont']),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  return measure(family) != measure('Daylight-NoSuchFont-${family.hashCode}');
}
