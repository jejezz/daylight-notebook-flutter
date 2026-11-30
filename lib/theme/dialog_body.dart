// 스크롤되는 대화상자의 내용 (UI_UX.md "대화상자"): 아래에 창 너비의 선을 그어 단추 줄과 나눈다. 선이 없으면 잘린
// 내용과 단추가 겹쳐 보인다. 쓰는 쪽은 AlertDialog 의 contentPadding 옆·아래를 비우고 actionsPadding 을
// [DialogBody.actionsPadding] 으로 둔다.

import 'package:flutter/material.dart';

class DialogBody extends StatelessWidget {
  const DialogBody({super.key, this.padding = EdgeInsets.zero, this.expand = true, required this.child});

  /// 선 아래 단추 줄의 여백 (위아래 같게).
  static const actionsPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 12);

  /// 내용의 여백. 선은 여백 없이 창 끝까지 간다.
  final EdgeInsetsGeometry padding;

  /// true 면 주어진 높이를 다 채우고(높이를 정한 창), false 면 내용만큼만(항목 수에 따라 줄어드는 목록).
  final bool expand;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        fit: expand ? FlexFit.tight : FlexFit.loose,
        child: Padding(padding: padding, child: child),
      ),
      const Divider(key: ValueKey('dialog-footer-divider'), height: 1),
    ],
  );
}
