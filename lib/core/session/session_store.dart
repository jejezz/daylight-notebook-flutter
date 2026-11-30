// 세션: 열려 있던 탭과 순서, 지금 탭, 커서, 스크롤 위치, 접힌 곳 (FEATURES.md F-04, V-02).
// 글은 여기에 없다. 저장하지 않은 글은 같은 id 의 백업(backup.dart)에 있고, 저장된 파일은 디스크에서 다시 읽는다.

import 'dart:io';

import 'json_file.dart';

class SessionTab {
  const SessionTab({
    required this.id,
    this.path,
    this.untitledNumber,
    this.cursorLine = 0,
    this.cursorColumn = 0,
    this.anchorLine,
    this.anchorColumn,
    this.language,
    this.topLine,
    this.folds = const [],
    this.bookmarks = const [],
    this.pane = 0,
    this.view,
    this.indent,
  });

  /// 백업 id 와 같다.
  final String id;
  final String? path;
  final int? untitledNumber;

  /// 0부터 센 커서(선택 끝) 위치.
  final int cursorLine;
  final int cursorColumn;

  /// 선택이 있으면 그 시작. 없으면 null.
  final int? anchorLine;
  final int? anchorColumn;

  /// 사용자가 직접 고른 구문 강조 언어 id (V-01). 판별한 언어면 null — 다음 실행 때 다시 판별한다.
  final String? language;

  /// 맨 위에 보이던 줄 (0부터, 실제 줄 번호). 줄 단위라 배율·글꼴이 바뀌어도 같은 곳이 보인다. 예전 세션에는 없다.
  final int? topLine;

  /// 접혀 있던 구간의 첫 줄들 (실제 줄 번호). 접힌 구간 안에 또 접힌 것은 남기지 않는다.
  final List<int> folds;

  /// 북마크한 줄 (실제 줄 번호, S-06).
  final List<int> bookmarks;

  /// 화면 분할 (F-10): 탭이 있던 영역 (0 또는 1).
  final int pane;

  /// 보기 방식 (W-01): `view`(뷰어만)·`split`(나란히)·`hex`(W-04, Hex 로 본 파일). 편집이면 null.
  final String? view;

  /// 사용자가 직접 고른 들여쓰기 (E-05: `tab`, `space4`). 판별한 것이면 null.
  final String? indent;

  Map<String, Object?> toJson() => {
    'id': id,
    if (path != null) 'path': path,
    if (untitledNumber != null) 'untitled': untitledNumber,
    'line': cursorLine,
    'column': cursorColumn,
    if (anchorLine != null) 'anchorLine': anchorLine,
    if (anchorColumn != null) 'anchorColumn': anchorColumn,
    if (language != null) 'language': language,
    if (topLine != null) 'top': topLine,
    if (folds.isNotEmpty) 'folds': folds,
    if (bookmarks.isNotEmpty) 'bookmarks': bookmarks,
    if (pane != 0) 'pane': pane,
    if (view != null) 'view': view,
    if (indent != null) 'indent': indent,
  };

  static SessionTab? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    int? n(String k) => j[k] is int ? j[k] as int : null;
    return SessionTab(
      id: j['id'] as String,
      path: j['path'] is String ? j['path'] as String : null,
      untitledNumber: n('untitled'),
      cursorLine: n('line') ?? 0,
      cursorColumn: n('column') ?? 0,
      anchorLine: n('anchorLine'),
      anchorColumn: n('anchorColumn'),
      language: j['language'] is String ? j['language'] as String : null,
      topLine: n('top'),
      folds: j['folds'] is List
          ? [
              for (final f in j['folds'] as List)
                if (f is int) f,
            ]
          : const [],
      bookmarks: j['bookmarks'] is List
          ? [
              for (final b in j['bookmarks'] as List)
                if (b is int) b,
            ]
          : const [],
      pane: n('pane') == 1 ? 1 : 0,
      view: j['view'] is String ? j['view'] as String : null,
      indent: j['indent'] is String ? j['indent'] as String : null,
    );
  }
}

class Session {
  const Session({
    this.tabs = const [],
    this.active = 0,
    this.folder,
    this.sidebar = false,
    this.sidebarWidth,
    this.split,
    this.splitRatio,
    this.otherActive,
  });

  final List<SessionTab> tabs;
  final int active;

  /// 폴더 사이드바 (F-09): 연 폴더, 보였는지, 폭.
  final String? folder;
  final bool sidebar;
  final double? sidebarWidth;

  /// 화면 분할 (F-10): 방향 `row`(좌우)·`column`(상하), 첫 영역의 몫, [active] 가 아닌 영역이 보던 탭의 자리.
  final String? split;
  final double? splitRatio;
  final int? otherActive;

  Map<String, Object?> toJson() => {
    'version': 1,
    'active': active,
    'tabs': [for (final t in tabs) t.toJson()],
    if (folder != null) 'folder': folder,
    if (sidebar) 'sidebar': true,
    if (sidebarWidth != null) 'sidebarWidth': sidebarWidth,
    if (split != null) 'split': split,
    if (splitRatio != null) 'splitRatio': splitRatio,
    if (otherActive != null) 'otherActive': otherActive,
  };

  static Session fromJson(Object? j) {
    if (j is! Map || j['tabs'] is! List) return const Session();
    final tabs = [for (final t in j['tabs'] as List) ?SessionTab.fromJson(t)];
    final active = j['active'] is int ? j['active'] as int : 0;
    return Session(
      tabs: tabs,
      active: tabs.isEmpty ? 0 : active.clamp(0, tabs.length - 1),
      folder: j['folder'] is String ? j['folder'] as String : null,
      sidebar: j['sidebar'] == true,
      sidebarWidth: j['sidebarWidth'] is num ? (j['sidebarWidth'] as num).toDouble() : null,
      split: j['split'] is String ? j['split'] as String : null,
      splitRatio: j['splitRatio'] is num ? (j['splitRatio'] as num).toDouble() : null,
      otherActive: j['otherActive'] is int ? j['otherActive'] as int : null,
    );
  }
}

class SessionStore {
  SessionStore(this.file);

  final File file;
  final _writer = SerialWriter();

  Future<Session> load() async => Session.fromJson(await readJsonFile(file));

  Future<void> save(Session session) => _writer.run(() => writeJsonFile(file, session.toJson()));
}
