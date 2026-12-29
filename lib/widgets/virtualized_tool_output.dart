import 'package:flutter/material.dart';

import '../theme/zai_colors.dart';

/// Builds a bounded [ListView.builder] for long monospaced tool outputs,
/// avoiding a single giant [SelectableText] layout for thousands of lines
/// (web `subscriberBufferMaxOps` / `rowsRangeMaxLimit`).
class VirtualizedToolOutput extends StatelessWidget {
  const VirtualizedToolOutput({
    super.key,
    required this.text,
    this.maxLines = 250,
    this.maxChars = 40000,
    this.itemHeight = 18,
  });

  final String text;
  final int maxLines;
  final int maxChars;
  final double itemHeight;

  static List<String> linesOf(
    String text, {
    int maxLines = 250,
    int maxChars = 40000,
  }) {
    final clipped = text.length > maxChars
        ? text.substring(0, maxChars)
        : text;
    final lines = clipped.split('\n');
    if (lines.length <= maxLines) return lines;
    return [
      ...lines.take(maxLines),
      '… (${lines.length - maxLines} lines hidden)',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final lines = linesOf(text, maxLines: maxLines, maxChars: maxChars);
    final height = (lines.length * itemHeight).clamp(0.0, 360.0).toDouble();
    return SizedBox(
      height: height,
      child: ListView.builder(
        physics: const ClampingScrollPhysics(),
        itemCount: lines.length,
        itemExtent: itemHeight,
        itemBuilder: (context, index) => SelectableText(
          lines[index],
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            color: colors.foreground,
          ),
          maxLines: 1,
        ),
      ),
    );
  }
}
