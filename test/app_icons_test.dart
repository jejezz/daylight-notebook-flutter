import 'dart:io';

import 'package:daylight_notebook/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a duotone icon draws the faint area under the outline in the same color', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: IconTheme(
          data: IconThemeData(color: Color(0xFF3366FF), size: 30),
          child: AppIcon(AppIcons.gear),
        ),
      ),
    );
    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons, hasLength(2));
    expect(icons[0].icon, AppIcons.gear.secondary);
    expect(icons[1].icon, AppIcons.gear.primary);
    expect(icons[0].color!.a, closeTo(AppIcon.secondaryOpacity, 0.01));
    expect(icons[1].color, const Color(0xFF3366FF));
    expect(AppIcons.gear.primary.fontFamily, 'PhosphorDuotone');
  });

  test('UI icons are Phosphor Duotone only (conventions/icons.md): no Material Icons in lib/', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'\bIcons\.\w').hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}
