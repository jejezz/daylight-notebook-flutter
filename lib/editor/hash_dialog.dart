// 해시 보기 (FEATURES.md E-10): 선택한 글(없으면 문서 전체)의 MD5·SHA 값을 보여 주고 복사한다.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/text/convert.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/dialog_body.dart';

Future<void> showHashDialog(BuildContext context, String text, {required bool selection}) {
  final hashes = hashesOf(text);
  return showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context);
      return AlertDialog(
        title: Text(selection ? l10n.hashTitleSelection : l10n.hashTitleDocument),
        contentPadding: EdgeInsets.zero,
        actionsPadding: DialogBody.actionsPadding,
        content: SizedBox(
          width: 568,
          child: DialogBody(
            expand: false,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.hashNote, style: theme.textTheme.bodySmall),
                  for (final (name, value) in hashes) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
                        IconButton(
                          key: ValueKey('hash-copy-$name'),
                          tooltip: l10n.hashCopy,
                          iconSize: 16,
                          visualDensity: VisualDensity.compact,
                          icon: const AppIcon(AppIcons.clipboardText),
                          onPressed: () => Clipboard.setData(ClipboardData(text: value)),
                        ),
                      ],
                    ),
                    SelectableText(value, key: ValueKey('hash-$name'), style: AppFonts.mono),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [TextButton(autofocus: true, onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
      );
    },
  );
}
