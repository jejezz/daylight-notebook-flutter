import 'package:daylight_notebook/core/platform/save_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<(String, List<String>?)> groups(String name) => [
    for (final g in saveTypeGroups(name, textLabel: 'text', otherLabel: (e) => 'other $e', allLabel: 'all'))
      (g.label!, g.extensions),
  ];

  test('the file types follow the extension of the suggested name', () {
    expect(groups('새 문서 1.txt').map((g) => g.$1), ['all', 'text']);
    expect(groups('main.DART').map((g) => g.$1), ['all', 'other dart']);
    expect(groups('새 문서 1.txt').last.$2, ['txt']);
    for (final name in ['Makefile', '.gitignore', 'odd.']) {
      expect(groups(name).map((g) => g.$1), ['all'], reason: name);
    }
  });

  test('the chosen extension is added only to a name without a dot', () {
    const txt = XTypeGroup(label: 'text', extensions: ['txt']);
    const all = XTypeGroup(label: 'all');
    expect(completeSavePath(r'C:\a.b\memo', txt), r'C:\a.b\memo.txt');
    expect(completeSavePath('/tmp/memo', txt), '/tmp/memo.txt');
    expect(completeSavePath(r'C:\x\memo.md', txt), r'C:\x\memo.md');
    expect(completeSavePath(r'C:\x\.env', txt), r'C:\x\.env');
    expect(completeSavePath(r'C:\x\Makefile', all), r'C:\x\Makefile');
    expect(completeSavePath(r'C:\x\memo', null), r'C:\x\memo');
    expect(completeSavePath(r'C:\x\memo', all, 'a.txt'), r'C:\x\memo.txt');
    expect(completeSavePath(r'C:\x\memo.md', all, 'a.txt'), r'C:\x\memo.md');
  });
}
