// 파일의 언어 판별과 구문 강조 규칙 (FEATURES.md V-01).
// daylight-taskbench lib/editor/file_language.dart 에서 옮겼다. 달라진 곳:
// - Dart 는 Taskbench 의 자체 강조(dart_highlight.dart) 대신 re_highlight 의 기본 규칙을 쓴다.
// - 언어를 더했다 (TypeScript, Java, Go, Rust, Ruby, PHP, C#, Lua, Makefile, 배치 파일, Nginx, TOML 등).
// - 확장자·파일 이름 다음에 첫 줄(#! 와 <?xml)로도 판별한다.
// - 직접 고를 수 있게 [all] 목록을 둔다. 일반 텍스트 이름의 번역은 화면이 맡는다.

import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/cmake.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/diff.dart';
import 'package:re_highlight/languages/dockerfile.dart';
import 'package:re_highlight/languages/dos.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/gradle.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/lua.dart';
import 'package:re_highlight/languages/makefile.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/nginx.dart';
import 'package:re_highlight/languages/perl.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/powershell.dart';
import 'package:re_highlight/languages/properties.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/ruby.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/scss.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

/// 파일 하나의 언어: 구문 강조 규칙을 정한다.
class FileLanguage {
  const FileLanguage(this.id, this.label, this.mode);

  final String id;

  /// 화면에 보일 이름. 일반 텍스트(`plain`)는 화면이 번역된 이름을 쓴다.
  final String label;

  /// 구문 강조 규칙. 일반 텍스트면 null (색 없이 보여 준다).
  final Mode? mode;

  bool get isPlain => mode == null;

  static const plain = FileLanguage('plain', 'Text', null);

  static final _bash = FileLanguage('bash', 'Shell', langBash);
  static final _cpp = FileLanguage('cpp', 'C/C++', langCpp);
  static final _ini = FileLanguage('ini', 'INI/TOML', langIni);
  static final _js = FileLanguage('javascript', 'JavaScript', langJavascript);
  static final _json = FileLanguage('json', 'JSON', langJson);
  static final _kotlin = FileLanguage('kotlin', 'Kotlin', langKotlin);
  static final _markdown = FileLanguage('markdown', 'Markdown', langMarkdown);
  static final _perl = FileLanguage('perl', 'Perl', langPerl);
  static final _python = FileLanguage('python', 'Python', langPython);
  static final _ruby = FileLanguage('ruby', 'Ruby', langRuby);
  static final _ts = FileLanguage('typescript', 'TypeScript', langTypescript);
  static final _xml = FileLanguage('xml', 'XML/HTML', langXml);
  static final _yaml = FileLanguage('yaml', 'YAML', langYaml);
  static final _makefile = FileLanguage('makefile', 'Makefile', langMakefile);
  static final _cmake = FileLanguage('cmake', 'CMake', langCmake);
  static final _dockerfile = FileLanguage('dockerfile', 'Dockerfile', langDockerfile);
  static final _batch = FileLanguage('dos', 'Batch', langDos);

  static final _byExtension = <String, FileLanguage>{
    'dart': FileLanguage('dart', 'Dart', langDart),
    'md': _markdown,
    'markdown': _markdown,
    'yaml': _yaml,
    'yml': _yaml,
    'json': _json,
    'arb': _json,
    'jsonc': _json,
    'xml': _xml,
    'plist': _xml,
    'svg': _xml,
    'html': _xml,
    'htm': _xml,
    'xaml': _xml,
    'csproj': _xml,
    'kt': _kotlin,
    'kts': _kotlin,
    'swift': FileLanguage('swift', 'Swift', langSwift),
    'gradle': FileLanguage('gradle', 'Gradle', langGradle),
    'cmake': _cmake,
    'sh': _bash,
    'bash': _bash,
    'zsh': _bash,
    'ps1': FileLanguage('powershell', 'PowerShell', langPowershell),
    'bat': _batch,
    'cmd': _batch,
    'properties': FileLanguage('properties', 'Properties', langProperties),
    'ini': _ini,
    'cfg': _ini,
    'conf': _ini,
    'toml': _ini,
    'c': _cpp,
    'h': _cpp,
    'cc': _cpp,
    'cpp': _cpp,
    'cxx': _cpp,
    'hpp': _cpp,
    'm': _cpp,
    'cs': FileLanguage('csharp', 'C#', langCsharp),
    'java': FileLanguage('java', 'Java', langJava),
    'go': FileLanguage('go', 'Go', langGo),
    'rs': FileLanguage('rust', 'Rust', langRust),
    'rb': _ruby,
    'php': FileLanguage('php', 'PHP', langPhp),
    'lua': FileLanguage('lua', 'Lua', langLua),
    'pl': _perl,
    'pm': _perl,
    'js': _js,
    'mjs': _js,
    'cjs': _js,
    'jsx': _js,
    'ts': _ts,
    'tsx': _ts,
    'py': _python,
    'pyw': _python,
    'css': FileLanguage('css', 'CSS', langCss),
    'scss': FileLanguage('scss', 'SCSS', langScss),
    'sql': FileLanguage('sql', 'SQL', langSql),
    'diff': FileLanguage('diff', 'Diff', langDiff),
    'patch': FileLanguage('diff', 'Diff', langDiff),
    'mk': _makefile,
  };

  static final _byName = <String, FileLanguage>{
    'cmakelists.txt': _cmake,
    'dockerfile': _dockerfile,
    'makefile': _makefile,
    'gnumakefile': _makefile,
    'gemfile': _ruby,
    'rakefile': _ruby,
    'nginx.conf': FileLanguage('nginx', 'Nginx', langNginx),
    '.bashrc': _bash,
    '.zshrc': _bash,
    '.profile': _bash,
    '.gitconfig': _ini,
    '.editorconfig': _ini,
  };

  /// 직접 고를 수 있는 언어 (이름순, 일반 텍스트가 맨 앞).
  static List<FileLanguage> get all {
    final seen = <String>{};
    final list = [
      for (final l in [..._byExtension.values, ..._byName.values])
        if (seen.add(l.id)) l,
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return [plain, ...list];
  }

  static FileLanguage? byId(String id) => id == plain.id ? plain : all.where((l) => l.id == id).firstOrNull;

  /// 파일 이름 → 확장자 → 첫 줄 순서로 정한다. [firstLine] 은 없어도 된다.
  static FileLanguage of(String? path, {String? firstLine}) {
    if (path != null) {
      final name = path.split(RegExp(r'[/\\]')).last.toLowerCase();
      final byName = _byName[name];
      if (byName != null) return byName;
      if (name.startsWith('dockerfile.')) return _dockerfile;
      final dot = name.lastIndexOf('.');
      if (dot > 0) {
        final byExt = _byExtension[name.substring(dot + 1)];
        if (byExt != null) return byExt;
      }
    }
    return _ofFirstLine(firstLine) ?? plain;
  }

  static FileLanguage? _ofFirstLine(String? line) {
    if (line == null) return null;
    final l = line.trimLeft();
    if (l.startsWith('<?xml') || l.startsWith('<!DOCTYPE html') || l.startsWith('<html')) return _xml;
    if (!l.startsWith('#!')) return null;
    if (RegExp(r'\b(ba|z|k)?sh\b').hasMatch(l)) return _bash;
    if (l.contains('python')) return _python;
    if (l.contains('node')) return _js;
    if (l.contains('ruby')) return _ruby;
    if (l.contains('perl')) return _perl;
    return null;
  }
}
