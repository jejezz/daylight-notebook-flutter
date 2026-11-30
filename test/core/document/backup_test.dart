import 'dart:io';

import 'package:daylight_notebook/core/document/backup.dart';
import 'package:daylight_notebook/core/document/text_format.dart';
import 'package:flutter_test/flutter_test.dart';

const cp949Crlf = TextFormat(encoding: TextEncoding.cp949, lineEnding: LineEnding.crlf);
const utf8Lf = TextFormat(encoding: TextEncoding.utf8, lineEnding: LineEnding.lf);

void main() {
  late Directory root;
  late BackupStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('dn_backup_');
    store = BackupStore(Directory('${root.path}/backups'));
  });
  tearDown(() => root.delete(recursive: true));

  String p(String name) => '${root.path}/$name';

  group('store', () {
    test('writes, lists and reads back an untitled document', () async {
      await store.write('a1', '새 글\n둘째 줄', const BackupMeta(title: '새 문서 1', format: utf8Lf));
      final list = await store.list();
      expect(list.single.id, 'a1');
      expect(list.single.meta.title, '새 문서 1');
      expect(list.single.meta.path, isNull);
      expect(await list.single.readText(), '새 글\n둘째 줄');
      expect(await list.single.origin(), BackupOrigin.untitled);
    });

    test('keeps the original format for saving after restore', () async {
      await store.write('b', 'x', const BackupMeta(path: '/x.txt', format: cp949Crlf, readOnly: true));
      final meta = (await store.list()).single.meta;
      expect(meta.format, cp949Crlf);
      expect(meta.readOnly, isTrue);
    });

    test('overwrites and deletes', () async {
      await store.write('c', 'one', const BackupMeta(format: utf8Lf));
      await store.write('c', 'two', const BackupMeta(format: utf8Lf));
      expect(await (await store.list()).single.readText(), 'two');
      await store.delete('c');
      expect(await store.list(), isEmpty);
      expect(Directory('${root.path}/backups').listSync(), isEmpty);
      await store.delete('c'); // 없는 것을 지워도 된다.
    });

    test('lists oldest first and skips broken entries', () async {
      await store.write('new', 'n', const BackupMeta(format: utf8Lf), now: DateTime.utc(2026, 11, 29, 12));
      await store.write('old', 'o', const BackupMeta(format: utf8Lf), now: DateTime.utc(2026, 11, 29, 9));
      File(p('backups/broken.json')).writeAsStringSync('{not json');
      File(p('backups/broken.txt')).writeAsStringSync('kept');
      File(p('backups/orphan.json')).writeAsStringSync('{}');
      expect([for (final b in await store.list()) b.id], ['old', 'new']);
      expect(File(p('backups/broken.txt')).existsSync(), isTrue);
    });

    test('large text is written correctly', () async {
      final text = '긴 줄 백업 확인 ${'x' * 100}\n' * 20000;
      await store.write('big', text, const BackupMeta(format: utf8Lf));
      expect(await (await store.list()).single.readText(), text);
    });

    test('rejects ids that could leave the folder', () {
      expect(() => store.write('../x', '', const BackupMeta(format: utf8Lf)), throwsArgumentError);
      expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(newBackupId()), isTrue);
      expect(newBackupId(), isNot(newBackupId()));
    });
  });

  group('origin', () {
    test('unchanged, changed and missing original file', () async {
      final file = File(p('doc.txt'))..writeAsStringSync('disk');
      final stat = file.statSync();
      final meta = BackupMeta(path: file.path, format: utf8Lf, diskModified: stat.modified, diskLength: stat.size);
      await store.write('d', 'edited', meta);
      final backup = (await store.list()).single;
      expect(await backup.origin(), BackupOrigin.diskUnchanged);

      file.writeAsStringSync('changed elsewhere');
      expect(await backup.origin(), BackupOrigin.diskChanged);

      file.deleteSync();
      expect(await backup.origin(), BackupOrigin.diskMissing);
    });
  });

  group('scheduler', () {
    const delay = Duration(milliseconds: 40);

    /// 부하가 걸린 CI 에서도 흔들리지 않게, 짧게 자지 않고 조건이 맞을 때까지 기다린다.
    Future<void> until(Future<bool> Function() done) async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!await done()) {
        if (DateTime.now().isAfter(deadline)) fail('timed out');
        await Future.delayed(const Duration(milliseconds: 10));
      }
    }

    Future<int> count() async => (await store.list()).length;

    test('writes only after typing stops', () async {
      final s = BackupScheduler(store, delay: delay);
      var snapshots = 0;
      for (var i = 0; i < 5; i++) {
        s.changed('t', () {
          snapshots++;
          return ('text $i', const BackupMeta(format: utf8Lf));
        });
      }
      expect(await store.list(), isEmpty);
      await until(() async => await count() == 1);
      expect(snapshots, 1, reason: 'the full text is built once, not per keystroke');
      expect(await (await store.list()).single.readText(), 'text 4');
      s.dispose();
    });

    test('clean cancels a pending backup and removes a written one', () async {
      final s = BackupScheduler(store, delay: delay);
      s.changed('t', () => ('a', const BackupMeta(format: utf8Lf)));
      await s.clean('t');
      await Future.delayed(delay * 3);
      expect(await store.list(), isEmpty);

      s.changed('t', () => ('b', const BackupMeta(format: utf8Lf)));
      await until(() async => await count() == 1);
      await s.clean('t');
      expect(await store.list(), isEmpty);
      s.dispose();
    });

    test('clean right after a flush is not undone by the write', () async {
      final s = BackupScheduler(store, delay: const Duration(hours: 1));
      s.changed('t', () => ('a', const BackupMeta(format: utf8Lf)));
      final flushing = s.flushAll();
      final cleaning = s.clean('t');
      await Future.wait([flushing, cleaning]);
      expect(await store.list(), isEmpty);
      s.dispose();
    });

    test('flushAll writes pending backups now', () async {
      final s = BackupScheduler(store, delay: const Duration(hours: 1));
      s.changed('x', () => ('1', const BackupMeta(format: utf8Lf)));
      s.changed('y', () => ('2', const BackupMeta(title: 'new', format: utf8Lf)));
      await s.flushAll();
      expect([for (final b in await store.list()) b.id]..sort(), ['x', 'y']);
      s.dispose();
    });

    test('a failing write is reported and does not stop later ones', () async {
      final errors = <String>[];
      final s = BackupScheduler(store, delay: delay, onError: (id, _) => errors.add(id));
      s.changed('bad', () => throw StateError('snapshot failed'));
      s.changed('ok', () => ('fine', const BackupMeta(format: utf8Lf)));
      await until(() async => errors.isNotEmpty && await count() == 1);
      expect(errors, ['bad']);
      expect((await store.list()).single.id, 'ok');
      s.dispose();
    });
  });
}
