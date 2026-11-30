import 'package:daylight_notebook/editor/editor_theme.dart';
import 'package:daylight_notebook/editor/indent_guides.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('indent levels', () {
    test('leading columns, tabs and blank lines', () {
      expect(leadingColumns('    x'), 4);
      expect(leadingColumns('\tx'), 4);
      expect(leadingColumns('   '), isNull);
      expect(leadingColumns(''), isNull);
    });

    test('indent unit is the smallest step', () {
      expect(detectIndentUnit(['a', '  b', '    c', '  d']), 2);
      expect(detectIndentUnit(['a', '    b', '        c']), 4);
      expect(detectIndentUnit(['a', 'b']), 2, reason: 'fallback');
    });

    test('a blank line inside a block keeps the shallower neighbour level', () {
      final lines = ['f() {', '    a();', '', '    b();', '}', '', 'g'];
      int level(int i) => indentLevelAt(lines.length, (j) => lines[j], i, 4);
      expect([for (var i = 0; i < lines.length; i++) level(i)], [0, 1, 1, 1, 0, 0, 0]);
    });
  });

  group('gutter colors', () {
    Future<EditorColors> colorsFor(WidgetTester tester, Brightness b) async {
      late EditorColors colors;
      await tester.pumpWidget(
        Theme(
          data: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue, brightness: b)),
          child: Builder(
            builder: (context) {
              final theme = b == Brightness.dark ? EditorColorTheme.githubDark : EditorColorTheme.githubLight;
              colors = EditorColors.of(context, theme);
              return const SizedBox();
            },
          ),
        ),
      );
      return colors;
    }

    testWidgets('gutter is a little lighter on dark themes and a little darker on light ones', (tester) async {
      final dark = await colorsFor(tester, Brightness.dark);
      final light = await colorsFor(tester, Brightness.light);
      expect(dark.gutterBackground.computeLuminance(), greaterThan(dark.background.computeLuminance()));
      expect(light.gutterBackground.computeLuminance(), lessThan(light.background.computeLuminance()));
      expect((dark.gutterBackground.computeLuminance() - dark.background.computeLuminance()).abs(), lessThan(0.05));
    });

    testWidgets('guide colors come from the editor theme', (tester) async {
      final c = await colorsFor(tester, Brightness.dark);
      expect(c.guideColors, isNotEmpty);
      expect(c.guideColors.first, c.highlight['keyword']!.color);
    });
  });
}
