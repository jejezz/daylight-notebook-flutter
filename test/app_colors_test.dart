import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/main.dart';
import 'package:daylight_notebook/settings/app_settings.dart';
import 'package:daylight_notebook/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/temp_dir.dart';

/// WCAG 대비.
double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  final themes = {
    for (final p in AccentPalette.values) ...{
      '${p.name} light': (p, AppTheme.light(palette: p).colorScheme),
      '${p.name} dark': (p, AppTheme.dark(palette: p).colorScheme),
    },
  };

  test('selected controls take the accent of the chosen palette, not the Material fallback', () {
    for (final MapEntry(key: name, value: (palette, s)) in themes.entries) {
      expect(s.primary, palette.primaryFor(s.brightness), reason: name);
      expect(s.secondaryContainer, s.primary, reason: name);
      expect(s.onSecondaryContainer, s.onPrimary, reason: name);
    }
  });

  test('text painted over a highlight stays readable in every palette', () {
    for (final MapEntry(key: name, value: (_, s)) in themes.entries) {
      final pairs = {
        'found': (s.tertiaryContainer, s.onTertiaryContainer),
        'added': (s.primaryContainer, s.onPrimaryContainer),
        'removed': (s.errorContainer, s.onErrorContainer),
      };
      for (final MapEntry(key: what, value: (background, text)) in pairs.entries) {
        expect(text, s.onSurface, reason: '$name $what: rich text keeps the body colour');
        expect(contrast(background, text), greaterThanOrEqualTo(4.5), reason: '$name $what');
        expect(background, isNot(s.surface), reason: '$name $what: the highlight must show');
      }
    }
  });

  testWidgets('the app theme follows the palette chosen in settings', (tester) async {
    SharedPreferences.setMockInitialValues({AppSettings.accentPaletteKey: 'slate'});
    final settings = await AppSettings.load();
    final root = Directory.systemTemp.createTempSync('dn_colors_');
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    addTearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => null,
    );

    await tester.pumpWidget(App(settings: settings, workspace: ws));
    await tester.pump(const Duration(milliseconds: 300));
    Color primary() => Theme.of(tester.element(find.byType(WorkspaceScreen))).colorScheme.primary;
    final brightness = Theme.of(tester.element(find.byType(WorkspaceScreen))).brightness;
    expect(primary(), AccentPalette.slate.primaryFor(brightness));

    await settings.setAccentPalette(AccentPalette.rose);
    await tester.pumpAndSettle();
    expect(primary(), AccentPalette.rose.primaryFor(brightness));
  });
}
