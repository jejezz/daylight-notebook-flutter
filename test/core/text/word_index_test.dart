import 'package:daylight_notebook/core/text/word_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('counts words of 3+ characters, Korean included, digits-only left out', () {
    final i = WordIndex.fromText('final value = valueOf(x); // 값을 읽는다 값을 123 ab');
    expect(i.countOf('value'), 1);
    expect(i.countOf('valueOf'), 1);
    expect(i.countOf('값을'), 0, reason: 'two characters');
    expect(i.countOf('읽는다'), 1);
    expect(i.countOf('123'), 0);
    expect(i.countOf('ab'), 0);
  });

  test('completion: case-insensitive prefix, most frequent first, same case before other case', () {
    final i = WordIndex.fromText('Value value value valueOf ValueError validate');
    expect(i.complete('val'), ['value', 'valueOf', 'validate', 'Value', 'ValueError']);
    expect(i.complete('Val').take(2), ['value', 'Value']);
    expect(i.complete('value'), ['valueOf', 'ValueError'], reason: 'the prefix itself is not offered');
    expect(i.complete('x'), isEmpty);
    expect(i.complete('va', limit: 2).length, 2);
  });

  test('the word being typed is not offered when it is its only occurrence', () {
    final i = WordIndex.fromText('applesauce apple');
    expect(i.complete('app', skipOnce: 'applesauce'), ['apple']);
    final twice = WordIndex.fromText('applesauce applesauce');
    expect(twice.complete('app', skipOnce: 'applesauce'), ['applesauce']);
  });

  test('Korean words complete too', () {
    final i = WordIndex.fromText('데이라이트 데이터베이스 데이터');
    expect(i.complete('데이'), ['데이터', '데이라이트', '데이터베이스']);
  });

  test('wordBefore: the word ending at the cursor, or null in the middle of a word', () {
    expect(wordBefore('let valu', 8), 'valu');
    expect(wordBefore('let valu = 1', 8), 'valu');
    expect(wordBefore('let value', 7), isNull);
    expect(wordBefore('x = ', 4), isNull);
    expect(wordBefore('값을 데이', 5), '데이');
  });
}
