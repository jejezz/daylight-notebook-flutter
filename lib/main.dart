// From jejezz/application-release-templates common/ @ conventions-v1.
//
// 새 앱의 시작점. 규약이 요구하는 연결을 한곳에 모았다:
//   창 크기(window_manager) · 추가 라이선스 · 설정 로드 · 라이트/다크 ·
//   언어 해석 · macOS 앱 메뉴 About · 앱 바 [설정 | 정보] · 빈 상태.
// 기존 앱에는 통째로 덮어쓰지 말고 필요한 부분만 옮긴다.

import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'about/about_dialog.dart';
import 'about/app_menu_bar.dart';
import 'about/extra_licenses.dart';
import 'app_identity.dart';
import 'core/document/backup.dart';
import 'core/document/safe_write.dart';
import 'core/platform/open_requests.dart';
import 'core/session/recent_files.dart';
import 'core/session/session_store.dart';
import 'editor/editor_document.dart';
import 'editor/editor_menus.dart';
import 'editor/editor_settings.dart';
import 'editor/session_keeper.dart';
import 'editor/workspace.dart';
import 'editor/workspace_screen.dart';
import 'l10n/app_localizations.dart';
import 'settings/app_settings.dart';
import 'theme/app_theme.dart';
import 'update/update_scope.dart';
import 'update/update_service.dart';
import 'window/full_screen.dart';
import 'window/title_bar_style.dart';
import 'window/window_placement.dart';

final bool _isDesktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerExtraLicenses();

  // 창을 실제로 보일 준비(위치·크기 계산)가 끝나면 호출할 함수. 첫 프레임이 그려지기 전에 부르면
  // 테마가 입혀지지 않은 빈 화면이 잠깐 보였다가 바뀌는 깜빡임이 생기므로, 첫 프레임 뒤로 미룬다
  // (window-placement.md §5 — windows/runner/flutter_window.cpp의 자동 show()도 지워야 한다).
  Future<void> Function()? showWindow;
  if (_isDesktop) {
    await windowManager.ensureInitialized();
    showWindow = await _prepareWindow();
  }

  final settings = await AppSettings.load();
  final editorSettings = await EditorSettings.load();
  // 들여 쓴 줄이 없는 문서의 들여쓰기 (E-05): 설정을 따른다.
  EditorDocument.defaultIndent = editorSettings.defaultIndent;
  editorSettings.addListener(() => EditorDocument.defaultIndent = editorSettings.defaultIndent);
  // 데스크톱이 아니거나 UPDATE_SERVER 가 비어 있으면 null — 업데이트 확인 없음.
  final updates = await UpdateService.create();
  // UpdateScope 는 MaterialApp 위에 둔다 — 정보 창이 이것을 읽어 "업데이트 확인" 단추를 붙인다.
  // 저장 전 원본 복사본은 앱 데이터 폴더에 둔다 (safe_write.dart). 폴더는 처음 저장할 때 만든다.
  // 앱 데이터 폴더: 저장 전 원본 복사본(safe_write.dart), 저장하지 않은 글 백업, 세션, 최근 파일.
  final support = (await getApplicationSupportDirectory()).path;
  String under(String name) => '$support${Platform.pathSeparator}$name';
  final recent = RecentFiles(File(under('recent.json')));
  await recent.load();
  final workspace = Workspace(copies: SaveCopies(Directory(under('save-copies'))), recent: recent);
  final keeper = SessionKeeper(
    workspace: workspace,
    sessions: SessionStore(File(under('session.json'))),
    backups: BackupStore(Directory(under('backups'))),
    onBackupError: (id, error) => debugPrint('backup $id failed: $error'),
  );
  // 첫 화면 전에 되살린다: 시작 화면이 잠깐 보였다가 탭으로 바뀌는 깜빡임을 막는다.
  final report = await keeper.restore();
  // 지난 실행에서 저장하다 꺼져 남은 원본 복사본 (safe_write.dart). 첫 화면에서 하나씩 묻는다.
  final pendingSaveCopies = await workspace.copies.pending();
  // OS 가 보낸 파일 열기 요청 (O-02, O-03). 화면이 붙기 전에 온 요청은 쌓아 둔다.
  final openRequests = OpenRequests();
  unawaited(openRequests.start(args));
  runApp(
    UpdateScope(
      service: updates,
      child: App(
        settings: settings,
        editorSettings: editorSettings,
        workspace: workspace,
        keeper: keeper,
        restoreReport: report,
        openRequests: openRequests,
        pendingSaveCopies: pendingSaveCopies,
        updates: updates,
      ),
    ),
  );

  if (showWindow != null) {
    final show = showWindow;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(show()));
  }
}

/// 파일 열기 요청을 받았을 때 창을 앞으로. 최소화돼 있으면 되살린다.
Future<void> _bringToFront() async {
  if (await windowManager.isMinimized()) await windowManager.restore();
  await windowManager.show();
  await windowManager.focus();
}

/// 다음 프레임이 그려질 때까지 기다린다. 지금 막 레이아웃이 바뀌어 다시 그려야 할 프레임이
/// 예약돼 있지 않을 수도 있어, 프레임을 하나 더 예약해 둔다.
Future<void> _nextFrame() {
  final completer = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) => completer.complete());
  WidgetsBinding.instance.scheduleFrame();
  return completer.future;
}

/// 창 크기·위치를 계산해 둔다. 창을 실제로 보이려면 돌려준 함수를 불러야 한다(첫 프레임이 그려진
/// 뒤에 부르는 것은 호출하는 쪽의 몫). ui-ux.md §5: 최소 크기는 960×600 이하. 편집기는 좁게 세워 두기도 해서 더 작게 둔다.
/// 위치는 center: true 대신 WindowPlacement — window-placement.md.
Future<Future<void> Function()> _prepareWindow() async {
  const size = Size(1200, 720);
  WindowPlacement? placement;
  if (WindowPlacement.enabled) {
    placement = WindowPlacement(await SharedPreferences.getInstance(), defaultSize: size);
  }
  final options = WindowOptions(
    size: size,
    minimumSize: const Size(640, 400),
    center: placement == null,
    title: AppIdentity.displayName,
  );
  final placed = Completer<void>();
  windowManager.waitUntilReadyToShow(options, () async {
    await placement?.placeInitially();
    placed.complete();
  });
  return () async {
    await placed.future;
    // 배치가 끝난 직후에도 Flutter가 그 크기로 다시 그릴 프레임이 아직 안 나왔을 수 있어, 한
    // 프레임 더 기다렸다가 보여준다 (창 안 내용이 잠깐 엉뚱한 크기로 보였다가 바뀌는 것을 막는다).
    await _nextFrame();
    await windowManager.show();
    await windowManager.focus();
    placement?.attach();
  };
}

class App extends StatefulWidget {
  const App({
    super.key,
    required this.settings,
    this.editorSettings,
    required this.workspace,
    this.keeper,
    this.restoreReport,
    this.openRequests,
    this.pendingSaveCopies = const [],
    this.updates,
  });

  final AppSettings settings;
  final Workspace workspace;

  /// 편집기 색 테마 등. 설정 창과 편집 화면이 읽는다.
  final EditorSettings? editorSettings;

  /// 세션·백업. 앱을 닫을 때 바로 쓰게 한다.
  final SessionKeeper? keeper;
  final RestoreReport? restoreReport;
  final OpenRequests? openRequests;
  final List<PendingSaveCopy> pendingSaveCopies;
  final UpdateService? updates;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  final _fullScreen = _isDesktop ? WindowFullScreen() : null;

  late final AppLifecycleListener _exitListener;

  /// 편집 화면이 지금 동작을 올리면 macOS 메뉴 막대가 파일·편집·보기 메뉴를 만든다 (O-07).
  final _menus = EditorMenuHub();

  @override
  void initState() {
    super.initState();
    // 닫을 때 저장 여부를 묻지 않는다: 저장하지 않은 글은 백업으로 남아 다음 실행 때 돌아온다 (F-05).
    _exitListener = AppLifecycleListener(onExitRequested: _onExitRequested);
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_syncTitleBar);
    _syncTitleBar();
    widget.updates?.startAutomaticCheck(_navigatorKey);
  }

  Future<AppExitResponse> _onExitRequested() async {
    try {
      await widget.keeper?.flush();
    } on Object catch (e) {
      debugPrint('session flush failed: $e');
    }
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    _exitListener.dispose();
    _menus.dispose();
    _fullScreen?.dispose();
    widget.settings.removeListener(_syncTitleBar);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // 앱에서 다크를 골라도 OS가 라이트면 제목 표시줄은 밝게 남는다 (theming.md §4).
  @override
  void didChangePlatformBrightness() => _syncTitleBar();

  /// 제목 표시줄의 밝기(theming.md §4)와 색(title-bar.md)을 앱 테마에 맞춘다.
  void _syncTitleBar() {
    if (!_isDesktop || Platform.isLinux) return;
    final brightness = switch (widget.settings.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    windowManager.setBrightness(brightness);
    final palette = widget.settings.accentPalette;
    applyTitleBarStyle(
      brightness == Brightness.dark ? AppTheme.dark(palette: palette) : AppTheme.light(palette: palette),
    );
  }

  void _showAbout() {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    final l10n = AppLocalizations.of(context);
    showAppAboutDialog(
      context,
      tagline: l10n.aboutTagline,
      description: l10n.aboutDescription,
      onCheckForUpdates: widget.updates == null ? null : () => widget.updates!.checkManually(context),
    );
  }

  void _checkForUpdates() {
    final context = _navigatorKey.currentContext;
    if (context != null) widget.updates?.checkManually(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppSettingsScope(
      settings: widget.settings,
      child: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => MaterialApp(
          navigatorKey: _navigatorKey,
          title: AppIdentity.displayName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(dense: _isDesktop, palette: widget.settings.accentPalette),
          darkTheme: AppTheme.dark(dense: _isDesktop, palette: widget.settings.accentPalette),
          themeMode: widget.settings.themeMode,
          locale: widget.settings.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: AppSettings.resolveLocale,
          builder: (context, child) => ListenableBuilder(
            listenable: _menus,
            builder: (context, _) => AppMenuBar(
              onAbout: _showAbout,
              onCheckForUpdates: widget.updates == null ? null : _checkForUpdates,
              extraMenus: _menus.value == null
                  ? const []
                  : buildEditorMenus(AppLocalizations.of(context), _menus.value!),
              child: child!,
            ),
          ),
          home: WorkspaceScreen(
            workspace: widget.workspace,
            onAbout: _showAbout,
            restoreReport: widget.restoreReport,
            openRequests: widget.openRequests,
            bringToFront: _isDesktop ? _bringToFront : null,
            fullScreen: _fullScreen,
            menuHub: _menus,
            pendingSaveCopies: widget.pendingSaveCopies,
          ),
        ),
      ),
    );
    final editorSettings = widget.editorSettings;
    return editorSettings == null ? app : EditorSettingsScope(settings: editorSettings, child: app);
  }
}
