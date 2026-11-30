import 'package:daylight_notebook/core/platform/shell_actions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reveal selects the file in Finder and Explorer; Linux opens the folder', () {
    expect(revealSpecs('/a/b.txt', HostOs.macos).single.arguments, ['-R', '/a/b.txt']);
    final win = revealSpecs(r'C:\a\b.txt', HostOs.windows).single;
    expect(win.executable, 'explorer.exe');
    expect(win.arguments, [r'/select,C:\a\b.txt']);
    final linux = revealSpecs('/a/b.txt', HostOs.linux).single;
    expect((linux.executable, linux.arguments.single), ('xdg-open', '/a'));
  });

  test('terminal: Terminal on macOS, Windows Terminal then cmd, the usual Linux terminals in order', () {
    expect(terminalSpecs('/a', HostOs.macos).single.arguments, ['-a', 'Terminal', '/a']);
    final win = terminalSpecs(r'C:\a', HostOs.windows);
    expect([for (final s in win) s.executable], ['wt.exe', 'cmd.exe']);
    expect(win.first.arguments, ['-d', r'C:\a']);
    expect(win.last.workingDirectory, r'C:\a');
    final linux = terminalSpecs('/a', HostOs.linux);
    expect(linux.first.executable, 'x-terminal-emulator');
    expect(linux.first.workingDirectory, '/a');
    expect(linux.map((s) => s.executable), containsAll(['gnome-terminal', 'konsole', 'xterm']));
  });

  test('launchFirst skips programs that are not installed', () async {
    expect(await launchFirst(const [LaunchSpec('daylight-no-such-program-xyz')]), isFalse);
    expect(await launchFirst(const [LaunchSpec('daylight-no-such-program-xyz'), LaunchSpec('true')]), isTrue);
  });
}
