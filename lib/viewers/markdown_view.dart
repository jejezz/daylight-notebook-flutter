// Markdown 미리 보기 (FEATURES.md W-01). 뷰어 등록부(viewer.dart)의 Markdown 뷰어가 쓴다. 나란히 볼 때는
// 바깥에서 스크롤 컨트롤러를 받아 편집기와 맞춘다 (viewer_pane.dart).
// daylight-taskbench lib/editor/markdown_view.dart 에서 옮겼다. 달라진 곳:
// - 배율·글꼴은 EditorSettings(배율 V-04, 글꼴 V-05)에서. 코드 블록은 편집기 글꼴.
// - 이름 없는 문서는 상대 경로 이미지의 기준 폴더가 없어 대신 글을 보인다.
// - 링크는 웹 주소(http·https)만 연다. 파일·앱 실행 주소는 열지 않는다 (Taskbench 와 같음).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../editor/editor_settings.dart';
import '../editor/editor_theme.dart';
import '../editor/editor_zoom.dart';

/// Markdown 을 그려 보인다. 색은 앱 테마, 글자 크기는 편집기 배율을 따른다.
class MarkdownView extends StatefulWidget {
  const MarkdownView({super.key, required this.text, this.baseDir, this.controller});

  final String text;

  /// 나란히 볼 때 편집기와 맞추는 스크롤. 없으면 스스로 만든다.
  final ScrollController? controller;

  /// 문서가 있는 폴더 (상대 경로 이미지의 기준). 이름 없는 문서는 null.
  final String? baseDir;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  ScrollController? _own;

  ScrollController get _scroll => widget.controller ?? (_own ??= ScrollController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = EditorSettingsScope.maybeOf(context);
    final zoom = settings?.zoom ?? 1;
    final font = settings?.font ?? const EditorFont();
    final sheet = MarkdownStyleSheet.fromTheme(theme).copyWith(
      // 배율은 아래 textScaler 로 한 번만 곱한다. 코드 글꼴은 배율 1 로.
      // 같은 모양이 코드 블록 안 글에도 쓰여, 배경을 칠하면 블록 안이 선택한 것처럼 보인다. 글자색으로만 구분한다.
      code: editorTextStyle(1, font).copyWith(backgroundColor: Colors.transparent, color: scheme.tertiary),
      codeblockPadding: const EdgeInsets.all(AppSpacing.md),
      codeblockDecoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      blockquoteDecoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      tableBorder: TableBorder.all(color: scheme.outlineVariant),
    );
    return ColoredBox(
      color: scheme.surface,
      child: ZoomWheel(
        scrollers: [_scroll],
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(zoom)),
          child: Markdown(
            key: const ValueKey('markdown-preview'),
            controller: _scroll,
            data: widget.text,
            selectable: true,
            styleSheet: sheet,
            padding: const EdgeInsets.all(AppSpacing.xl),
            extensionSet: md.ExtensionSet.gitHubFlavored,
            onTapLink: (_, href, _) => _open(href),
            imageBuilder: (uri, title, alt) => _image(uri, alt),
            // 할 일 목록의 네모. 기본은 Material 아이콘인데 앱에는 그 글리프가 없다 (Phosphor 만 쓴다, icons.md).
            checkboxBuilder: (checked) => Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: AppIcon(
                checked ? AppIcons.checkSquare : AppIcons.square,
                size: (theme.textTheme.bodyMedium?.fontSize ?? 14) + 2,
                color: checked ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(Uri uri, String? alt) {
    final l10n = AppLocalizations.of(context);
    final fallback = Text(alt == null || alt.isEmpty ? l10n.markdownImageUnavailable : l10n.markdownImage(alt));
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return Image.network(uri.toString(), errorBuilder: (_, _, _) => fallback);
    }
    final String path;
    if (uri.scheme == 'file') {
      path = uri.toFilePath();
    } else if (uri.path.startsWith('/')) {
      path = Uri.decodeComponent(uri.path);
    } else if (widget.baseDir != null) {
      path = '${widget.baseDir}${Platform.pathSeparator}${Uri.decodeComponent(uri.path)}';
    } else {
      return fallback;
    }
    return Image.file(File(path), errorBuilder: (_, _, _) => fallback);
  }

  /// 웹 주소만 연다. 그 밖의 링크(상대 경로, 파일, 앱 실행 주소)는 열지 않는다.
  static Future<void> _open(String? href) async {
    final uri = href == null ? null : Uri.tryParse(href);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
