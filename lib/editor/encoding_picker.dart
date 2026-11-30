// "그 밖의 인코딩…" 고르기 (FEATURES.md C-05). 상태 줄 인코딩 메뉴에는 자주 쓰는 넷만 두고 나머지는 여기서 고른다.

import 'package:flutter/material.dart';

import '../core/document/text_format.dart';
import '../l10n/app_localizations.dart';
import '../theme/dialog_body.dart';

/// 고른 인코딩, 닫으면 null. [title] 은 다시 열기·바꿔 저장 중 무엇인지.
Future<TextEncoding?> showEncodingPicker(BuildContext context, {required String title, TextEncoding? current}) =>
    showDialog<TextEncoding>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        return AlertDialog(
          title: Text(title),
          contentPadding: const EdgeInsets.only(top: 8),
          actionsPadding: DialogBody.actionsPadding,
          content: SizedBox(
            width: 360,
            child: DialogBody(
              expand: false,
              child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 8),
              children: [
                for (final e in TextEncoding.values)
                  if (!e.common)
                    ListTile(
                      key: ValueKey('encoding-${e.name}'),
                      dense: true,
                      selected: e == current,
                      title: Text(e.label),
                      trailing: e.detail == null
                          ? null
                          : Text(
                              e.detail!,
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                      onTap: () => Navigator.of(context).pop(e),
                    ),
              ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel))],
        );
      },
    );
