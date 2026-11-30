// 편집기 글꼴 도우미 (FEATURES.md V-05). 설치된 글꼴 목록은 러너가 읽어 준다 (core/platform/system_fonts.dart).
// 여기는 그려 보고 아는 것들: 이름의 글꼴이 실제로 쓰이는지, 고정폭인지.

import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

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

/// [style] 의 글꼴이 고정폭인지: 좁은 글자와 넓은 글자의 폭이 같은지 그려 본다. 글자 칸을 맞춰 그리는 보기(Hex)가
/// 고정폭이 아닌 글꼴을 고른 때에도 어긋나지 않게 쓴다.
bool isMonospaceStyle(TextStyle style) {
  double widthOf(String text) {
    final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  final narrow = widthOf('iiiiiiii');
  return (widthOf('WWWWWWWW') - narrow).abs() < 0.5 && (widthOf('00000000') - narrow).abs() < 0.5;
}
