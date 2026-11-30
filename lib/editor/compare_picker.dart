// "비교할 것 고르기" (W-07): 지금 탭과 비교할 다른 쪽 — 열린 다른 탭, 디스크에 저장된 것(고친 파일이면), 디스크의 다른 파일.

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/dialog_body.dart';
import 'editor_document.dart';

sealed class CompareChoice {
  const CompareChoice();
}

class CompareWithTab extends CompareChoice {
  const CompareWithTab(this.document);
  final EditorDocument document;
}

/// 같은 파일의 디스크에 저장된 것.
class CompareWithSaved extends CompareChoice {
  const CompareWithSaved();
}

/// 파일을 고른다.
class CompareWithFile extends CompareChoice {
  const CompareWithFile();
}

Future<CompareChoice?> showComparePicker(
  BuildContext context, {
  required EditorDocument current,
  required List<EditorDocument> others,
  required String Function(EditorDocument) titleOf,
}) => showDialog<CompareChoice>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget tile(CompareChoice choice, String title, {String? subtitle, Key? key}) => ListTile(
      key: key,
      dense: true,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => Navigator.of(context).pop(choice),
    );
    return AlertDialog(
      title: Text(l10n.compareWith(titleOf(current))),
      contentPadding: const EdgeInsets.only(top: 8),
      actionsPadding: DialogBody.actionsPadding,
      content: SizedBox(
        width: 420,
        child: DialogBody(
          expand: false,
          child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            if (current.path != null && current.dirty)
              tile(const CompareWithSaved(), l10n.compareSaved, key: const ValueKey('compare-saved')),
            for (final d in others)
              tile(CompareWithTab(d), titleOf(d), subtitle: d.path, key: ValueKey('compare-tab-${d.id}')),
            tile(const CompareWithFile(), l10n.compareFile, key: const ValueKey('compare-file')),
            if (others.isEmpty && !(current.path != null && current.dirty))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Text(l10n.compareNoTabs, style: theme.textTheme.bodySmall),
              ),
          ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel))],
    );
  },
);
