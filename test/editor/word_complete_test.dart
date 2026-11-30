import 'dart:io';

import 'package:daylight_notebook/core/document/safe_write.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:daylight_notebook/editor/editor_settings.dart';
import 'package:daylight_notebook/editor/word_complete.dart';
import 'package:daylight_notebook/editor/workspace.dart';
import 'package:daylight_notebook/editor/workspace_screen.dart';
import 'package:daylight_notebook/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/temp_dir.dart';

/// 입력기가 하듯 글자를 넣는다. 포크는 통째 값이 아니라 바뀐 조각(delta)으로 받고, 입력 통로에 폭 없는 공백 하나를 둔다.
/// 포크는 입력 50 ms 뒤에 자동 완성 후보를 묻는다.
Future<void> typeLikeIme(WidgetTester tester, String text) async {
  final setClient = tester.testTextInput.log.lastWhere((c) => c.method == 'TextInput.setClient');
  final client = (setClient.arguments as List).first as int;
  final state = tester.testTextInput.editingState!;
  final old = state['text'] as String;
  final at = state['selectionBase'] as int;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.textInput.name,
    SystemChannels.textInput.codec.encodeMethodCall(
      MethodCall('TextInputClient.updateEditingStateWithDeltas', [
        client,
        {
          'deltas': [
            {
              'oldText': old,
              'deltaText': text,
              'deltaStart': at,
              'deltaEnd': at,
              'selectionBase': at + text.length,
              'selectionExtent': at + text.length,
              'selectionAffinity': 'TextAffinity.downstream',
              'selectionIsDirectional': false,
              'composingBase': -1,
              'composingExtent': -1,
            },
          ],
        },
      ]),
    ),
    (_) {},
  );
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  group('prompts builder', () {
    EditorDocument doc(String text) {
      final d = EditorDocument(
        id: 'd',
        untitledNumber: 1,
        text: text,
        format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
      );
      addTearDown(d.dispose);
      return d;
    }

    CodeAutocompleteEditingValue? ask(EditorDocument d, String line, int offset) =>
        WordPromptsBuilder(d)
            .build(_FakeContext(), CodeLine(line), CodeLineSelection.collapsed(index: 0, offset: offset));

    test('the index is built on first use; then two typed characters at a word end get suggestions', () async {
      final d = doc('valueOf value validate\n');
      expect(ask(d, 'va', 2), isNull, reason: 'index not built yet');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final v = ask(d, 'va', 2)!;
      expect(v.input, 'va');
      expect([for (final p in v.prompts) p.word], ['value', 'valueOf', 'validate']);
      expect(ask(d, 'v', 1), isNull, reason: 'one character is too short');
      expect(ask(d, 'value', 2), isNull, reason: 'cursor in the middle of a word');
    });

    test('edits refresh the index after a pause', () async {
      final d = doc('alpha');
      d.words;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      d.controller.text = 'alpha omega';
      expect(ask(d, 'om', 2), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(ask(d, 'om', 2)!.prompts.single.word, 'omega');
    });
  });

  group('in the editor', () {
    late Directory root;
    late Workspace ws;
    late EditorSettings settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = await EditorSettings.load();
      root = Directory.systemTemp.createTempSync('dn_words_');
      ws = Workspace(copies: SaveCopies(Directory('${root.path}/copies')), windows: false);
    });
    tearDown(() async {
      ws.dispose();
      await deleteTempDir(root);
    });

    Future<EditorDocument> open(WidgetTester tester) async {
      final doc = ws.newFile();
      doc.controller.text = 'connection connect\n';
      doc.words; // 색인을 미리 만든다
      await tester.pumpWidget(
        EditorSettingsScope(
          settings: settings,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WorkspaceScreen(workspace: ws, onAbout: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      doc.focusNode.requestFocus();
      doc.controller.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
      await tester.pump();
      return doc;
    }

    testWidgets('typing a prefix shows suggestions; Enter inserts the first', (tester) async {
      final doc = await open(tester);
      await typeLikeIme(tester, 'con');
      expect(doc.controller.text, 'connection connect\ncon');
      expect(find.byKey(const ValueKey('word-completion')), findsOneWidget);
      expect(find.textContaining('nection'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 50));
      expect(doc.controller.text, 'connection connect\nconnect', reason: 'shorter of the equally frequent words first');
      expect(find.byKey(const ValueKey('word-completion')), findsNothing);
      // 편집 뒤 400 ms 에 낱말 색인을 다시 만드는 타이머가 끝나게.
      await tester.pump(const Duration(milliseconds: 600));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('the setting turns it off', (tester) async {
      settings.setWordCompletion(false);
      final doc = await open(tester);
      await typeLikeIme(tester, 'con');
      expect(doc.controller.text, 'connection connect\ncon');
      expect(find.byKey(const ValueKey('word-completion')), findsNothing);
      // 편집 뒤 400 ms 에 낱말 색인을 다시 만드는 타이머가 끝나게.
      await tester.pump(const Duration(milliseconds: 600));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });
}

class _FakeContext extends Fake implements BuildContext {}
