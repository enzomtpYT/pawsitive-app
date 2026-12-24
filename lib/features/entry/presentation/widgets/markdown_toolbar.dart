import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';

class MarkdownToolbar extends StatelessWidget {
  final TextEditingController controller;

  const MarkdownToolbar({
    super.key,
    required this.controller,
  });

  void _wrapSelection(String prefix, String suffix, String placeholder) {
    final text = controller.text;
    final selection = controller.selection;
    if (!selection.isValid || selection.isCollapsed) {
      final start = selection.isValid ? selection.start : text.length;
      final newText =
          text.replaceRange(start, start, '$prefix$placeholder$suffix');
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: start + prefix.length,
          extentOffset: start + prefix.length + placeholder.length,
        ),
      );
    } else {
      final selectedText = text.substring(selection.start, selection.end);
      final newText = text.replaceRange(
          selection.start, selection.end, '$prefix$selectedText$suffix');
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: selection.start + prefix.length,
          extentOffset: selection.end + prefix.length,
        ),
      );
    }
  }

  void _insertLinePrefix(String prefix) {
    final text = controller.text;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final lastNewline = text.lastIndexOf('\n', start > 0 ? start - 1 : 0);
    final lineStart = lastNewline == -1 ? 0 : lastNewline + 1;
    final newText = text.replaceRange(lineStart, lineStart, prefix);
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + prefix.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final l10n = context.l10n;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.format_bold_rounded, size: 18),
            tooltip: l10n.entryMarkdownBoldTooltip,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () =>
                _wrapSelection('**', '**', l10n.entryMarkdownBoldPlaceholder),
          ),
          IconButton(
            icon: const Icon(Icons.format_italic_rounded, size: 18),
            tooltip: l10n.entryMarkdownItalicTooltip,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () =>
                _wrapSelection('*', '*', l10n.entryMarkdownItalicPlaceholder),
          ),
          IconButton(
            icon: const Icon(Icons.format_strikethrough_rounded, size: 18),
            tooltip: l10n.entryMarkdownStrikeTooltip,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () =>
                _wrapSelection('~~', '~~', l10n.entryMarkdownStrikePlaceholder),
          ),
          Container(
            height: 16,
            width: 1,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          IconButton(
            icon: const Icon(Icons.format_list_bulleted_rounded, size: 18),
            tooltip: l10n.entryMarkdownBulletTooltip,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => _insertLinePrefix('- '),
          ),
          IconButton(
            icon: const Icon(Icons.format_list_numbered_rounded, size: 18),
            tooltip: l10n.entryMarkdownNumberedTooltip,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => _insertLinePrefix('1. '),
          ),
        ],
      ),
    );
  }
}
