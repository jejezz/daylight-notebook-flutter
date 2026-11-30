import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/whitespace_marks.dart';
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
    root = Directory.systemTemp.createTempSync('dn_ws_');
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
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  RenderObject marks(WidgetTester tester) =>
      tester.renderObject(find.descendant(of: find.byType(WhitespaceMarks), matching: find.byType(CustomPaint)));

  test('both are off by default and persist', () async {
    expect((settings.showWhitespace, settings.showLineEnds), (false, false));
    settings
      ..setShowWhitespace(true)
      ..setShowLineEnds(true);
    final again = await EditorSettings.load();
    expect((again.showWhitespace, again.showLineEnds), (true, true));
  });

  testWidgets('off: nothing is drawn', (tester) async {
    ws.fromClipboard('a  b\tc\nx');
    await pump(tester);
    await settle(tester);
    expect(marks(tester), paintsNothing);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a dot per space, an arrow per tab (three strokes), wide letters included', (tester) async {
    settings.setShowWhitespace(true);
    ws.fromClipboard('a  b\tc\n한 글  끝');
    await pump(tester);
    await settle(tester);
    expect(marks(tester), paintsExactlyCountTimes(#drawCircle, 5));
    expect(marks(tester), paintsExactlyCountTimes(#drawLine, 3));
    expect(marks(tester), paintsExactlyCountTimes(#drawRRect, 0));
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the dots sit between the letters around them', (tester) async {
    settings.setShowWhitespace(true);
    ws.fromClipboard('한 a');
    await pump(tester);
    await settle(tester);
    // 점 하나: "한" 의 오른쪽 끝과 "a" 의 왼쪽 사이. 위치는 편집기가 그린 줄에서 얻으므로 한글처럼 넓은 글자도 맞는다
    // (시험 글꼴은 모든 글자 폭이 같아 넓이 차이는 여기서 보이지 않는다).
    final x = _expectedX(tester);
    expect(
      marks(tester),
      paints..something((method, args) => method == #drawCircle && ((args[0] as Offset).dx - x).abs() < 0.6),
    );
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('line endings: the document\'s name after every line but the last; the command toggles it', (
    tester,
  ) async {
    ws.fromClipboard('one\r\ntwo\r\nthree');
    await pump(tester);
    await settle(tester);
    expect(marks(tester), paintsNothing);
    ws.active!.focusNode.requestFocus();
    // 명령 팔레트·메뉴와 같은 명령 (설정을 바꾼다).
    settings.setShowLineEnds(true);
    await settle(tester);
    expect(marks(tester), paintsExactlyCountTimes(#drawRRect, 2));
    final widget = tester.widget<WhitespaceMarks>(find.byType(WhitespaceMarks));
    expect(widget.lineEnd, 'CRLF');
    expect(widget.spaces, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
  });
}

/// "한 a" 의 공백 가운데: 편집기가 그린 줄에서 공백 앞뒤 위치를 물어 얻는다.
double _expectedX(WidgetTester tester) {
  final w = tester.widget<WhitespaceMarks>(find.byType(WhitespaceMarks));
  final p = w.indicator.value!.paragraphs.first;
  final a = p.getOffset(const TextPosition(offset: 1))!.dx;
  final b = p.getOffset(const TextPosition(offset: 2))!.dx;
  return w.textInset + (a + b) / 2;
}
