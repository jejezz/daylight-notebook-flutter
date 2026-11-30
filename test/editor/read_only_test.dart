import 'dart:io';

import 'package:daylight_notebook/core/document/document_io.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_readonly_'));
  tearDown(() async {
    // 지울 수 있게 권한을 돌려 둔다.
    for (final f in root.listSync(recursive: true).whereType<File>()) {
      if (!Platform.isWindows) Process.runSync('chmod', ['644', f.path]);
    }
    await deleteTempDir(root);
  });

  File locked(String name, String text) {
    final f = File('${root.path}/$name')..writeAsStringSync(text);
    Process.runSync('chmod', ['444', f.path]);
    return f;
  }

  test('a file without write permission opens as noPermission, and checking does not touch it', () async {
    final f = locked('ro.txt', 'text');
    final before = f.statSync().modified;
    final loaded = await readDocument(f.path);
    expect(loaded.readOnly, ReadOnlyReason.noPermission);
    expect(f.statSync().modified, before);
    expect(f.readAsStringSync(), 'text');
    final ok = File('${root.path}/rw.txt')..writeAsStringSync('x');
    expect((await readDocument(ok.path)).readOnly, isNull);
  }, skip: Platform.isWindows ? 'chmod' : null);

  test('toggle: lock and unlock; forced reasons cannot be unlocked', () {
    final d = EditorDocument(
      id: 'd',
      untitledNumber: 1,
      text: 'x',
      format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    );
    addTearDown(d.dispose);
    expect(d.canToggleReadOnly, isTrue);
    d.toggleReadOnly();
    expect(d.readOnly, ReadOnlyReason.locked);
    d.toggleReadOnly();
    expect(d.readOnly, isNull);
    d.readOnly = ReadOnlyReason.binary;
    expect(d.canToggleReadOnly, isFalse);
    d.toggleReadOnly();
    expect(d.readOnly, ReadOnlyReason.binary);
    d.readOnly = ReadOnlyReason.noPermission;
    d.toggleReadOnly();
    expect(d.readOnly, isNull);
  });

  test('permission errors are recognised by their OS codes', () {
    expect(isPermissionDenied(const FileSystemException('x', 'p', OSError('denied', 13))), !Platform.isWindows);
    expect(isPermissionDenied(const FileSystemException('x', 'p', OSError('missing', 2))), isFalse);
    expect(isPermissionDenied(StateError('no')), isFalse);
  });

  testWidgets('the badge unlocks a no-permission file; saving it then offers Save As', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await EditorSettings.load();
    final ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    addTearDown(ws.dispose);
    final f = locked('note.txt', 'old');
    final doc = (await tester.runAsync(() => ws.open(f.path)))!;
    await tester.pumpWidget(
      EditorSettingsScope(
        settings: settings,
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WorkspaceScreen(workspace: ws, onAbout: () {}, pickSave: (_, _) async => null),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(doc.readOnly, ReadOnlyReason.noPermission);
    await tester.tap(find.byKey(const ValueKey('status-read-only')));
    await tester.pump();
    expect(doc.readOnly, isNull);
    expect(find.byKey(const ValueKey('status-read-only')), findsNothing);

    doc.controller.text = 'new';
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('save-button')));
    for (var i = 0; i < 20 && find.textContaining('저장할 권한이 없습니다').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.textContaining('note.txt 에 저장할 권한이 없습니다'), findsOneWidget);
    expect(find.text('다른 이름으로 저장…'), findsOneWidget);
    expect(f.readAsStringSync(), 'old');
    await tester.pump(const Duration(seconds: 9));
  }, skip: Platform.isWindows);
}
