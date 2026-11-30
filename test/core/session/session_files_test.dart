import 'dart:io';

import 'package:daylight_notebook/core/session/recent_files.dart';
import 'package:daylight_notebook/core/session/session_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/temp_dir.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('dn_session_'));
  tearDown(() => deleteTempDir(root));

  File f(String name) => File('${root.path}/$name');

  group('recent files', () {
    test('newest first, no duplicates, limited, persisted', () async {
      final r = RecentFiles(f('recent.json'), limit: 3);
      await r.add('/a');
      await r.add('/b');
      await r.add('/a');
      expect(r.paths, ['/a', '/b']);
      await r.add('/c');
      await r.add('/d');
      expect(r.paths, ['/d', '/c', '/a']);

      final again = RecentFiles(f('recent.json'), limit: 3);
      await again.load();
      expect(again.paths, ['/d', '/c', '/a']);
    });

    test('remove takes it out of the list only', () async {
      final file = f('kept.txt')..writeAsStringSync('x');
      final r = RecentFiles(f('recent.json'));
      await r.add(file.path);
      await r.add('/other');
      var notified = 0;
      r.addListener(() => notified++);
      await r.remove(file.path);
      expect(r.paths, ['/other']);
      expect(notified, 1);
      expect(file.existsSync(), isTrue);
    });

    test('a broken file loads as empty', () async {
      f('recent.json').writeAsStringSync('{oops');
      final r = RecentFiles(f('recent.json'));
      await r.load();
      expect(r.paths, isEmpty);
    });
  });

  group('session store', () {
    test('round trip', () async {
      final store = SessionStore(f('session.json'));
      await store.save(
        const Session(
          active: 1,
          tabs: [
            SessionTab(id: 'a', path: '/x.txt', cursorLine: 3, cursorColumn: 4),
            SessionTab(id: 'b', untitledNumber: 2, cursorLine: 1, anchorLine: 0, anchorColumn: 0),
          ],
        ),
      );
      final s = await store.load();
      expect(s.active, 1);
      expect(s.tabs[0].path, '/x.txt');
      expect((s.tabs[0].cursorLine, s.tabs[0].cursorColumn, s.tabs[0].anchorLine), (3, 4, null));
      expect((s.tabs[1].untitledNumber, s.tabs[1].anchorLine), (2, 0));
    });

    test('missing or broken file is an empty session; bad entries are skipped', () async {
      expect((await SessionStore(f('none.json')).load()).tabs, isEmpty);
      f('s.json').writeAsStringSync('{"active": 9, "tabs": [{"id": "ok"}, {"path": "no id"}, 3]}');
      final s = await SessionStore(f('s.json')).load();
      expect(s.tabs.single.id, 'ok');
      expect(s.active, 0);
    });
  });
}
