import 'dart:io';

import 'package:daylight_notebook/core/document/document_io.dart';
import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/editor/editor_commands.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/editor_toolbar.dart';
import 'package:daylight_notebook/editor/file_language.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

void main() {
  late Directory root;
  late Workspace ws;
  late EditorSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await EditorSettings.load();
    root = Directory.systemTemp.createTempSync('dn_toolbar_');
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

  Finder inToolbar(Finder matching) => find.descendant(of: find.byType(EditorToolbar), matching: matching);
  Finder key(String name) => find.byKey(ValueKey(name));

  testWidgets('the toolbar sits under the tabs: language on the left, document buttons on the right', (tester) async {
    final doc = ws.fromClipboard('# title');
    doc.chooseLanguage(FileLanguage.byId('markdown')!);
    await pump(tester);
    await settle(tester);

    expect(inToolbar(find.text('Markdown')), findsOneWidget);
    final tabs = tester.getRect(key('tabs-0'));
    final bar = tester.getRect(find.byType(EditorToolbar));
    expect(bar.top, greaterThanOrEqualTo(tabs.bottom));
    expect(tester.getRect(find.byType(CodeEditor)).top, greaterThanOrEqualTo(bar.bottom));

    // 왼쪽부터 배율, 모두 접기, 모두 펴기, 미리 보기, 나란히, 저장.
    final order = [
      'toolbar-zoom', 'fold-all', 'unfold-all', 'preview-toggle', 'split-preview-toggle', 'save-button', 'save-as-button',
    ];
    final lefts = [for (final k in order) tester.getTopLeft(key(k)).dx];
    expect(lefts, [...lefts]..sort());
    expect(key('format-button'), findsNothing, reason: 'Markdown has no formatter');

    // 문서의 단추는 앱 바에 없다.
    expect(find.descendant(of: find.byType(AppBar), matching: key('save-button')), findsNothing);
    expect(find.descendant(of: find.byType(AppBar), matching: key('preview-toggle')), findsNothing);
  });

  testWidgets('preview hides the folding buttons; JSON gets a format button that formats', (tester) async {
    final doc = ws.fromClipboard('{"a":1}');
    doc.chooseLanguage(FileLanguage.byId('json')!);
    await pump(tester);
    await settle(tester);
    await tester.tap(key('format-button'));
    await settle(tester);
    expect(doc.controller.text, contains('"a": 1'));

    doc.chooseLanguage(FileLanguage.byId('markdown')!);
    await settle(tester);
    await tester.tap(key('preview-toggle'));
    await settle(tester);
    expect(doc.preview, isTrue);
    expect(key('fold-all'), findsNothing);
    expect(key('preview-toggle'), findsOneWidget);
  });

  /// 저장은 실제 입출력이다: 조건이 될 때까지 시간을 흘려보낸다.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(done(), isTrue);
  }

  Future<void> pumpPicking(WidgetTester tester, PickSavePath pickSave) => tester.pumpWidget(
    EditorSettingsScope(
      settings: settings,
      child: MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WorkspaceScreen(workspace: ws, onAbout: () {}, pickSave: pickSave),
      ),
    ),
  );

  testWidgets('an unchanged saved document can still be saved under another name', (tester) async {
    final original = File('${root.path}/a.txt')..writeAsStringSync('hello');
    final names = ['b.txt', 'c.txt'];
    final picked = <String>[];
    await pumpPicking(tester, (suggested, _) async {
      picked.add(suggested);
      return FileSaveLocation('${root.path}/${names[picked.length - 1]}');
    });
    final doc = (await tester.runAsync(() => ws.open(original.path)))!;
    await settle(tester);
    expect(doc.dirty, isFalse);
    expect(tester.widget<IconButton>(key('save-button')).onPressed, isNull);

    await tester.tap(key('save-as-button'));
    await until(tester, () => doc.path!.endsWith('b.txt'));
    expect(File('${root.path}/b.txt').readAsStringSync(), 'hello');
    expect(picked, ['a.txt']);

    // 편집기에 포커스가 있을 때의 단축키.
    await tester.tap(find.byType(CodeEditor));
    await settle(tester);
    final mod = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await until(tester, () => doc.path!.endsWith('c.txt'));
    expect(picked, ['a.txt', 'b.txt']);
    expect(original.readAsStringSync(), 'hello');

    // 탭 메뉴에도 있다.
    await tester.tapAt(
      tester.getCenter(find.descendant(of: key('tabs-0'), matching: find.text('c.txt'))),
      buttons: kSecondaryButton,
    );
    await settle(tester);
    expect(key('tab-menu-file.save'), findsOneWidget);
    expect(key('tab-menu-file.saveAs'), findsOneWidget);
  });

  testWidgets('a partly unreadable file is saved under another name, never over itself', (tester) async {
    const bytes = [0x61, 0x80, 0xFF, 0xFF, 0x62, 0x0A];
    final file = File('${root.path}/junk.txt')..writeAsBytesSync(bytes);
    var target = file.path;
    var asked = 0;
    await pumpPicking(tester, (_, _) async {
      asked++;
      return FileSaveLocation(target);
    });
    final doc = (await tester.runAsync(() => ws.open(file.path)))!;
    await settle(tester);
    expect(doc.readOnly, ReadOnlyReason.undecodable);

    // 먼저 묻고, 취소하면 저장 창도 띄우지 않는다.
    await tester.tap(key('save-as-button'));
    await settle(tester);
    await tester.tap(find.text('취소'));
    await settle(tester);
    expect(asked, 0);

    // 같은 이름으로 저장 (⌘S / Ctrl+S 가 부르는 것)도 같은 것을 묻는다.
    (tester.state(find.byType(WorkspaceScreen)) as EditorCommandHost).save(doc);
    await settle(tester);
    await tester.tap(find.text('취소'));
    await settle(tester);
    expect(file.readAsBytesSync(), bytes);

    // 원본을 고르면 쓰지 않는다.
    Future<void> saveAs() async {
      await tester.tap(key('save-as-button'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, '다른 이름으로 저장…'));
      await settle(tester);
    }

    await saveAs();
    expect(find.textContaining('덮어쓰지 않습니다'), findsOneWidget);
    expect(file.readAsBytesSync(), bytes);

    // 알림은 닫을 수 있다.
    await tester.pumpAndSettle();
    await tester.tap(key('snack-close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('덮어쓰지 않습니다'), findsNothing);

    target = '${root.path}/clean.txt';
    await saveAs();
    await until(tester, () => doc.path!.endsWith('clean.txt'));
    expect(File(target).readAsStringSync(), 'a\uFFFD\uFFFD\uFFFDb\n');
    expect(file.readAsBytesSync(), bytes);
    expect(doc.readOnly, isNull);
    expect(doc.dirty, isFalse);
  });

  testWidgets('the save dialog gets file types; a name without extension takes the chosen one', (tester) async {
    File('${root.path}/taken.txt').writeAsStringSync('keep me');
    final asked = <(String, List<String>)>[];
    var answer = '${root.path}/memo';
    await pumpPicking(tester, (suggested, types) async {
      asked.add((suggested, [for (final t in types) t.label!]));
      return FileSaveLocation(answer, activeFilter: types.first);
    });
    final doc = ws.fromClipboard('new text');
    await settle(tester);

    await tester.tap(key('save-button'));
    await until(tester, () => doc.path != null);
    expect(asked.single.$1, '새 문서 1.txt');
    expect(asked.single.$2, ['텍스트 문서 (*.txt)', '모든 파일 (*.*)']);
    expect(doc.path, endsWith('memo.txt'));
    expect(File('${root.path}/memo.txt').readAsStringSync(), 'new text');

    // 확장자를 붙였더니 이미 있는 파일: 묻고, 취소하면 그대로 둔다.
    answer = '${root.path}/taken';
    await tester.tap(key('save-as-button'));
    await settle(tester);
    expect(find.text('파일이 이미 있습니다'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await settle(tester);
    expect(File('${root.path}/taken.txt').readAsStringSync(), 'keep me');
    expect(doc.path, endsWith('memo.txt'));

    await tester.tap(key('save-as-button'));
    await settle(tester);
    await tester.tap(find.text('덮어쓰기'));
    await until(tester, () => doc.path!.endsWith('taken.txt'));
    expect(File('${root.path}/taken.txt').readAsStringSync(), 'new text');
  });

  testWidgets('each split pane has its own toolbar and its buttons act on that pane', (tester) async {
    final left = ws.fromClipboard('left');
    final right = ws.fromClipboard('right');
    ws.moveToOtherPane(right);
    await pump(tester);
    await settle(tester);
    expect(find.byType(EditorToolbar), findsNWidgets(2));
    expect(ws.focusedPane, 1);

    final leftBar = find.descendant(of: key('pane-0'), matching: key('fold-all'));
    await tester.tap(leftBar);
    await settle(tester);
    expect(ws.focusedPane, 0);
    expect(ws.active, same(left));
    expect(tester.takeException(), isNull);
  });
}
