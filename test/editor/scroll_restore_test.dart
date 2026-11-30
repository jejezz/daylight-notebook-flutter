import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/folding.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_scroll_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('the editor opens scrolled to the restored top line and reports it back', (tester) async {
    final doc = ws.fromClipboard(List.generate(1000, (i) => 'line $i').join('\n'));
    doc.restoreTopLine = 400;
    await pump(tester);
    await settle(tester);

    expect(doc.restoreTopLine, isNull, reason: 'used once');
    expect(doc.scroll.verticalScroller.offset, greaterThan(0));
    expect(doc.topIndex, 400);
    expect(doc.indicator!.value!.paragraphs.first.index, 400);

    // 사용자가 스크롤하면 맨 위 줄이 따라간다.
    final lineHeight = doc.indicator!.value!.paragraphs.first.preferredLineHeight;
    doc.scroll.verticalScroller.jumpTo(100 * lineHeight);
    await settle(tester);
    expect(doc.topIndex, 100);
  });

  testWidgets('a top line near the end stops at the bottom of the document', (tester) async {
    final doc = ws.fromClipboard(List.generate(50, (i) => 'line $i').join('\n'));
    doc.restoreTopLine = 49;
    await pump(tester);
    await settle(tester);
    final vertical = doc.scroll.verticalScroller;
    expect(vertical.offset, vertical.position.maxScrollExtent);
  });

  testWidgets('restored folds are applied, then the top line is found below them; folding does not mark it modified', (
    tester,
  ) async {
    // 블록 20개, 각 블록은 머리 줄 + 들여 쓴 줄 9개 (일반 텍스트는 들여쓰기로 접는다).
    final text = [
      for (var b = 0; b < 20; b++) ...['block $b', for (var i = 0; i < 9; i++) '    body $b.$i'],
    ].join('\n');
    final file = File('${root.path}/blocks.txt')..writeAsStringSync(text);
    final doc = await tester.runAsync(() => ws.open(file.path));
    doc!.restoreFolds = [0, 10, 20]; // 앞 블록 셋을 접었다
    doc.restoreTopLine = 50; // block 5
    await pump(tester);
    for (var i = 0; i < 40 && (doc.restoreFolds != null || doc.restoreTopLine != null); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(doc.restoreFolds, isNull);
    expect(foldedLines(doc.controller.codeLines), [0, 10, 20]);
    expect(doc.restoreTopLine, isNull);
    await tester.pump();
    expect(realLineOf(doc.controller.codeLines, doc.topIndex), 50);
    expect(doc.dirty, isFalse);
  });
}
