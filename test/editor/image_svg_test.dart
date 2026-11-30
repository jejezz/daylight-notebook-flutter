import 'dart:convert';
import 'dart:io';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/document_io.dart';
import 'package:daylight_notebook/core/document/image_kind.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_menus.dart';
import 'package:daylight_notebook/editor/session_keeper.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:daylight_notebook/viewers/image_view.dart';
import 'package:daylight_notebook/viewers/svg_view.dart';
import 'package:daylight_notebook/viewers/viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../support/temp_dir.dart';

/// 3 × 2 빨간 PNG.
final _png = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAYAAACddGYaAAAAEUlEQVR4nGP4z8DwH4YZkDkAm34L9XKwuTwAAAAASUVORK5CYII=',
);

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="20"><rect width="40" height="20" fill="red"/></svg>';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorMenuHub hub;

  setUp(() {
    root = Directory.systemTemp.createTempSync('dn_img_');
    ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    hub = EditorMenuHub();
  });
  tearDown(() async {
    ws.dispose();
    hub.dispose();
    await deleteTempDir(root);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WorkspaceScreen(workspace: ws, onAbout: () {}, menuHub: hub),
    ),
  );
  Future<void> settle(WidgetTester tester) => tester.pump(const Duration(milliseconds: 300));

  /// 진짜 파일 읽기·그림 풀기를 기다린다.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  String path(String name) => '${root.path}/$name';

  testWidgets('a PNG opens in the image viewer: no editor, no status bar, no save; size and kind are shown', (
    tester,
  ) async {
    File(path('red.png')).writeAsBytesSync(_png);
    await pump(tester);
    await tester.runAsync(() => ws.open(path('red.png')));
    await settle(tester);
    final doc = ws.active!;
    expect(
      (doc.image, doc.viewOnly, doc.readOnly, doc.viewMode),
      (ImageKind.png, true, ReadOnlyReason.image, ViewMode.view),
    );
    await waitFor(tester, find.textContaining('3 × 2'));
    expect(find.byType(ImageView), findsOneWidget);
    expect(find.byType(CodeEditor), findsNothing);
    expect(tester.widget<Text>(find.byKey(const ValueKey('zoom-info'))).data, startsWith('PNG'));
    expect(find.byKey(const ValueKey('save-button')), findsNothing);
    expect(find.byKey(const ValueKey('toolbar-zoom')), findsNothing, reason: 'the viewer zooms the image itself');
    expect(find.textContaining('3 × 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-toggle')), findsNothing);
    final commands = hub.value!.commands;
    for (final id in [CommandIds.save, CommandIds.saveAs, CommandIds.find, CommandIds.goToLine]) {
      expect(commands[id].enabled, isFalse, reason: id);
    }
    expect(commands[CommandIds.closeTab].enabled, isTrue);
    doc.togglePreview();
    expect(doc.viewMode, ViewMode.view, reason: 'an image cannot be edited');
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a file named .png that holds text opens as text', (tester) async {
    File(path('fake.png')).writeAsStringSync('not an image');
    await pump(tester);
    await tester.runAsync(() => ws.open(path('fake.png')));
    await settle(tester);
    expect(ws.active!.image, isNull);
    expect(ws.active!.controller.text, 'not an image');
    await tester.pump(const Duration(milliseconds: 600));
  });

  test('an image tab comes back from the session as an image', () async {
    File(path('red.png')).writeAsBytesSync(_png);
    SessionKeeper keeper(Workspace w) => SessionKeeper(
      workspace: w,
      sessions: SessionStore(File(path('session.json'))),
      backups: BackupStore(Directory(path('backups'))),
      backupDelay: const Duration(milliseconds: 10),
      sessionDelay: const Duration(milliseconds: 10),
    );
    final first = keeper(ws);
    await first.restore();
    await ws.open(path('red.png'));
    await first.flush();
    first.dispose();

    final next = Workspace(copies: SaveCopies(Directory(path('copies'))), windows: false);
    final k = keeper(next);
    await k.restore();
    expect(next.active!.image, ImageKind.png);
    k.dispose();
    next.dispose();
  });

  testWidgets('an SVG opens as source; 👁 draws it, side by side shows both', (tester) async {
    File(path('box.svg')).writeAsStringSync(_svg);
    await pump(tester);
    await tester.runAsync(() => ws.open(path('box.svg')));
    await settle(tester);
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-toggle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('preview-toggle')));
    await settle(tester);
    expect(find.byType(SvgView), findsOneWidget);
    expect(find.textContaining('SVG'), findsOneWidget);
    ws.active!.setViewMode(ViewMode.split);
    await settle(tester);
    expect(find.byType(CodeEditor), findsOneWidget);
    expect(find.byType(SvgView), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('a broken SVG says so and keeps the source', (tester) async {
    File(path('bad.svg')).writeAsStringSync('<svg><rect');
    await pump(tester);
    await tester.runAsync(() => ws.open(path('bad.svg')));
    ws.active!.setViewMode(ViewMode.view);
    await settle(tester);
    await waitFor(tester, find.byKey(const ValueKey('svg-error')));
    expect(find.byKey(const ValueKey('svg-error')), findsOneWidget);
    expect(ws.active!.controller.text, '<svg><rect');
    await tester.pump(const Duration(milliseconds: 600));
  });
}
