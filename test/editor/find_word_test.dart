import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:daylight_notebook/editor/editor_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// 문서 안 찾기 줄이 폴더 찾기와 같은 규칙을 쓰는지 (포크의 CodeFindController + 앱의 식·바꿀 글 함수).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<EditorDocument> open(String text, String pattern, {bool regex = false, bool word = false}) async {
    final doc = EditorDocument(
      id: 'd',
      untitledNumber: 1,
      text: text,
      format: const TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf),
    );
    addTearDown(doc.dispose);
    doc.find.findMode();
    if (regex) doc.find.toggleRegex();
    if (word) doc.find.toggleWholeWord();
    doc.find.findInputController.text = pattern;
    for (var i = 0; i < 200 && (doc.find.value?.searching ?? true); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return doc;
  }

  int count(EditorDocument d) => d.find.value?.result?.matches.length ?? 0;

  test('whole word counts Korean as word characters', () async {
    expect(count(await open('함수 함수를 (함수) 새함수', '함수', word: true)), 2);
    expect(count(await open('cat concat (cat)', 'cat', word: true)), 2);
  });

  test(r'\w in a regex matches Korean words', () async {
    expect(count(await open('이름=홍길동, name_1', r'\w+', regex: true)), 3);
  });

  test(r'replace all expands $1 and is one undo step', () async {
    final d = await open('이름=홍길동\n나이=20\n', r'(\w+)=(\w+)', regex: true);
    d.find.replaceInputController.text = r'$2 ($1)';
    d.find.replaceAllMatches();
    expect(d.controller.text, '홍길동 (이름)\n20 (나이)\n');
    d.controller.undo();
    expect(d.controller.text, '이름=홍길동\n나이=20\n');
  });

  test('a broken regex finds nothing instead of failing', () async {
    final d = await open('abc', '(', regex: true);
    expect(count(d), 0);
  });

  test(r'find in selection works with the app rules: Korean \w and $1, only inside', () async {
    final d = await open('이름=홍길동\n나이=20\n키=180\n', r'(\w+)=(\w+)', regex: true);
    expect(count(d), 3);
    // 둘째·셋째 줄만 선택하고 켠다.
    d.controller.selection = const CodeLineSelection(baseIndex: 1, baseOffset: 0, extentIndex: 2, extentOffset: 6);
    d.find.toggleInSelection();
    for (var i = 0; i < 200 && d.find.value!.searching; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(count(d), 2);
    d.find.replaceInputController.text = r'$1: $2';
    d.find.replaceAllMatches();
    expect(d.controller.text, '이름=홍길동\n나이: 20\n키: 180\n');
  });
}
