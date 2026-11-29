// 단어 자동 완성 (FEATURES.md E-08): 입력하면서 문서 안 낱말을 제안한다. 후보는 EditorDocument.words (word_index.dart).
// 창은 포크의 CodeAutocomplete 가 띄운다 — 줄이 바뀔 때(입력)만 묻고, 한글 조합 중에는 묻지 않는다. ↑↓ 로 고르고 Enter 로 넣는다.
// 클릭으로도 넣는다. 다른 키를 치면 닫힌다.

import 'package:flutter/material.dart';
import 'package:re_editor/re_editor.dart';

import '../core/text/word_index.dart';
import '../theme/app_theme.dart';
import 'editor_document.dart';

/// 낱말 [minPrefix] 자 이상을 쓰면 제안한다.
class WordPromptsBuilder implements CodeAutocompletePromptsBuilder {
  WordPromptsBuilder(this.document, {this.minPrefix = 2, this.enabled = true});

  final EditorDocument document;
  final int minPrefix;

  /// 꺼져 있으면 아무것도 제안하지 않는다 (설정, 큰 파일, 읽기 전용).
  final bool enabled;

  @override
  CodeAutocompleteEditingValue? build(BuildContext context, CodeLine codeLine, CodeLineSelection selection) {
    if (!enabled) return null;
    final prefix = wordBefore(codeLine.text, selection.extentOffset);
    if (prefix == null || prefix.length < minPrefix) return null;
    final words = document.words.complete(prefix);
    if (words.isEmpty) return null;
    return CodeAutocompleteEditingValue(input: prefix, prompts: [for (final w in words) _WordPrompt(w)], index: 0);
  }
}

class _WordPrompt extends CodePrompt {
  const _WordPrompt(String word) : super(word: word);

  @override
  CodeAutocompleteResult get autocomplete => CodeAutocompleteResult.fromWord(word);

  @override
  bool match(String input) => true;
}

/// 제안 창.
PreferredSizeWidget wordCompletionView(
  BuildContext context,
  ValueNotifier<CodeAutocompleteEditingValue> notifier,
  ValueChanged<CodeAutocompleteResult> onSelected,
) => _WordPopup(notifier: notifier, onSelected: onSelected);

class _WordPopup extends StatelessWidget implements PreferredSizeWidget {
  const _WordPopup({required this.notifier, required this.onSelected});

  static const _rowHeight = 24.0;
  static const _width = 260.0;

  final ValueNotifier<CodeAutocompleteEditingValue> notifier;
  final ValueChanged<CodeAutocompleteResult> onSelected;

  @override
  Size get preferredSize => Size(_width, notifier.value.prompts.length * _rowHeight + AppSpacing.xs * 2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ValueListenableBuilder<CodeAutocompleteEditingValue>(
      valueListenable: notifier,
      builder: (context, value, _) => Material(
        key: const ValueKey('word-completion'),
        elevation: 4,
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: _width,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, prompt) in value.prompts.indexed)
                  InkWell(
                    onTap: () => onSelected(value.copyWith(index: i).autocomplete),
                    child: Container(
                      height: _rowHeight,
                      color: i == value.index ? scheme.secondaryContainer : null,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: prompt.word.substring(0, value.input.length),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: prompt.word.substring(value.input.length)),
                          ],
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontFamilyFallback: const ['Menlo', 'Consolas'],
                          color: i == value.index ? scheme.onSecondaryContainer : scheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
