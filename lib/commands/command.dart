// 명령 등록부 (PLAN.md §4.2): 모든 동작을 Command(id, 이름, 기본 단축키, 실행 조건, 실행) 하나로 등록하고
// 단축키·메뉴 막대·앱 바 툴팁이 이것을 읽는다. 명령 팔레트(S-08, M2)·단축키 바꾸기(A-03, M5)·매크로(E-12)도 여기에 기댄다.
//
// 키는 플랫폼마다 따로 적지 않는다: [CommandKey.mod] 는 macOS 에서 ⌘, Windows·Linux 에서 Ctrl 이다.
// 한쪽에만 있는 키(Windows 의 Ctrl+H 바꾸기 등)는 [KeyPlatform] 으로 표시한다.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

enum KeyPlatform { all, mac, other }

/// 명령의 단축키 하나.
class CommandKey {
  const CommandKey(
    this.key, {
    this.mod = false,
    this.control = false,
    this.shift = false,
    this.alt = false,
    this.platform = KeyPlatform.all,
  });

  final LogicalKeyboardKey key;

  /// macOS ⌘, 그 밖 Ctrl.
  final bool mod;

  /// 어느 플랫폼에서나 Control (macOS 의 ⌃). 예: 줄로 이동 Ctrl+G — ⌘G 는 macOS 의 "다음 찾기"다.
  final bool control;
  final bool shift;
  final bool alt;
  final KeyPlatform platform;

  bool appliesTo({required bool mac}) => platform == KeyPlatform.all || (platform == KeyPlatform.mac) == mac;

  SingleActivator activator({required bool mac}) =>
      SingleActivator(key, meta: mod && mac, control: control || (mod && !mac), shift: shift, alt: alt);

  /// 사람이 읽는 표기. macOS 는 ⌃⌥⇧⌘ 기호, 그 밖은 Ctrl+Alt+Shift+키.
  String label({required bool mac}) {
    final name = _keyName(key);
    if (mac) {
      return '${control ? '⌃' : ''}${alt ? '⌥' : ''}${shift ? '⇧' : ''}${mod ? '⌘' : ''}$name';
    }
    return [if (control || mod) 'Ctrl', if (alt) 'Alt', if (shift) 'Shift', name].join('+');
  }

  static String _keyName(LogicalKeyboardKey k) => switch (k) {
    LogicalKeyboardKey.equal => '=',
    LogicalKeyboardKey.minus => '-',
    LogicalKeyboardKey.comma => ',',
    LogicalKeyboardKey.bracketLeft => '[',
    LogicalKeyboardKey.bracketRight => ']',
    LogicalKeyboardKey.numpadAdd => 'Num +',
    LogicalKeyboardKey.numpadSubtract => 'Num -',
    LogicalKeyboardKey.numpad0 => 'Num 0',
    _ => k.keyLabel.toUpperCase(),
  };
}

/// 명령 하나. 화면 상태가 바뀌면 다시 만든다 (가볍다).
class Command {
  const Command({required this.id, required this.label, this.keys = const [], this.enabled = true, required this.run});

  /// 바뀌지 않는 이름 (`file.save`). 단축키 바꾸기·매크로가 이것으로 가리킨다.
  final String id;
  final String Function(AppLocalizations l10n) label;

  /// 첫 키가 메뉴·툴팁에 보이는 대표 키다.
  final List<CommandKey> keys;

  /// false 면 메뉴에서 흐리고, 단축키를 가로채지 않는다 (편집기 등 다른 곳이 그 키를 받는다).
  final bool enabled;
  final VoidCallback run;

  List<CommandKey> keysFor({required bool mac}) => [
    for (final k in keys)
      if (k.appliesTo(mac: mac)) k,
  ];

  CommandKey? primaryKey({required bool mac}) {
    final list = keysFor(mac: mac);
    return list.isEmpty ? null : list.first;
  }
}

class CommandRegistry {
  CommandRegistry(Iterable<Command> commands) : _byId = {for (final c in commands) c.id: c} {
    assert(_byId.length == commands.length, 'duplicate command id');
  }

  final Map<String, Command> _byId;

  Iterable<Command> get all => _byId.values;

  Command operator [](String id) => _byId[id] ?? (throw ArgumentError.value(id, 'id', 'unknown command'));

  Command? maybe(String id) => _byId[id];

  /// 지금 쓸 수 있는 명령의 단축키 (CallbackShortcuts 에 넘긴다).
  Map<ShortcutActivator, VoidCallback> shortcuts({required bool mac}) => {
    for (final c in all)
      if (c.enabled)
        for (final k in c.keysFor(mac: mac)) k.activator(mac: mac): c.run,
  };

  /// "이름 (단축키)" — 앱 바 단추의 툴팁.
  String tooltip(String id, AppLocalizations l10n, {required bool mac}) {
    final c = this[id];
    final key = c.primaryKey(mac: mac);
    return key == null ? c.label(l10n) : '${c.label(l10n)} (${key.label(mac: mac)})';
  }

  /// 두 명령이 같은 키를 쓰는 경우 (시험이 막는다).
  List<String> conflicts({required bool mac}) {
    final seen = <SingleActivator, String>{};
    final out = <String>[];
    for (final c in all) {
      for (final k in c.keysFor(mac: mac)) {
        final a = k.activator(mac: mac);
        final other = seen.entries.where((e) => _same(e.key, a)).firstOrNull;
        if (other != null) {
          out.add('${other.value} / ${c.id}: ${k.label(mac: mac)}');
        } else {
          seen[a] = c.id;
        }
      }
    }
    return out;
  }

  static bool _same(SingleActivator a, SingleActivator b) =>
      a.trigger == b.trigger && a.control == b.control && a.meta == b.meta && a.shift == b.shift && a.alt == b.alt;
}
