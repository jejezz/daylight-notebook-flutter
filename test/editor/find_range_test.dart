// 찾기의 "선택 영역에서" 범위 칠하기(Q-02)와, 직접 고른 들여쓰기가 다음 실행에도 남는 것(E-05).

import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/core/text/indent.dart';
import 'package:daylight_notebook/editor/find_range_highlight.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_range_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
  });
  tearDown(() async {
    ws.dispose();
    await deleteTempDir(root);
  });

  testWidgets('find in selection paints the range until it is turned off', (tester) async {
    final doc = ws.newFile();
    doc.controller.text = 'one two\nthree four\nfive six';
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    await settle();
    List<Rect> rects() {
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(FindRangeHighlight), matching: find.byType(CustomPaint)),
      );
      return (paint.painter! as FindRangePainter).rects();
    }

    expect(rects(), isEmpty);
    doc.controller.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 4, extentIndex: 1, extentOffset: 5);
    doc.find.findMode();
    await settle();
    doc.find.toggleInSelection();
    await settle();
    final painted = rects();
    expect(painted, hasLength(2), reason: '두 줄에 걸친 범위');
    expect(painted.first.left, greaterThan(painted.last.left), reason: '첫 줄은 중간부터');
    expect(painted.first.top, lessThan(painted.last.top));

    // 커서를 옮겨도 범위는 그대로 칠한다.
    doc.controller.selection = const CodeLineSelection.collapsed(index: 2, offset: 0);
    await settle();
    expect(rects(), hasLength(2));

    doc.find.toggleInSelection();
    await settle();
    expect(rects(), isEmpty);
    expect(tester.takeException(), isNull);
    doc.find.close();
    await settle();
  });

  test('a chosen indent is kept in the session; a detected one is not', () {
    final doc = ws.newFile();
    expect(doc.chosenIndent, isNull);
    doc.setIndent(const IndentStyle.tabs());
    expect(doc.chosenIndent, 'tab');
    doc.setIndent(const IndentStyle.spaces(2));
    expect(doc.chosenIndent, 'space2');

    const tab = SessionTab(id: 'a', indent: 'space2');
    expect(SessionTab.fromJson(tab.toJson())!.indent, 'space2');
    expect(SessionTab.fromJson(const SessionTab(id: 'b').toJson())!.indent, isNull);
  });
}
