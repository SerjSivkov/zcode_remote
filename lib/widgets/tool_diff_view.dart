import 'package:flutter/material.dart';

import '../relay/models/tool_diff.dart';

/// Renders a [ToolDiff] as highlighted lines: additions on green, removals on red.
class ToolDiffView extends StatelessWidget {
  const ToolDiffView({super.key, required this.diff});

  final ToolDiff diff;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      height: 1.35,
    );

    final height = (diff.lines.length * 20.0).clamp(0.0, 360.0).toDouble();
    return Container(
      width: double.infinity,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: ListView.builder(
        physics: const ClampingScrollPhysics(),
        itemCount: diff.lines.length,
        itemExtent: 20,
        itemBuilder: (context, index) =>
            _DiffLineRow(line: diff.lines[index], style: mono),
      ),
    );
  }
}

class _DiffLineRow extends StatelessWidget {
  const _DiffLineRow({required this.line, required this.style});

  final DiffLine line;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, gutter) = switch (line.kind) {
      DiffLineKind.added => (_diffAddBg(context), _diffAddFg(context), '+'),
      DiffLineKind.removed =>
        (_diffRemoveBg(context), _diffRemoveFg(context), '−'),
      DiffLineKind.hunk => (
          Theme.of(context).colorScheme.surfaceContainerHighest,
          Theme.of(context).colorScheme.outline,
          '',
        ),
      DiffLineKind.context => (
          Colors.transparent,
          Theme.of(context).colorScheme.onSurfaceVariant,
          ' ',
        ),
    };

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 12,
            child: Text(gutter, style: style?.copyWith(color: fg)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              line.text.isEmpty ? ' ' : line.text,
              style: style?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

Color _diffAddBg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0x3327D17F)
    : const Color(0x2216A34A);
Color _diffAddFg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF7EE2B0)
    : const Color(0xFF15803D);
Color _diffRemoveBg(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark
        ? const Color(0x33F0616D)
        : const Color(0x22DC2626);
Color _diffRemoveFg(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark
        ? const Color(0xFFF19AA1)
        : const Color(0xFFB91C1C);

/// Diff stat colors for file list rows.
Color diffAddedForeground(BuildContext context) => _diffAddFg(context);
Color diffRemovedForeground(BuildContext context) => _diffRemoveFg(context);
