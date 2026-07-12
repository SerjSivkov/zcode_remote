import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// A minimal, dependency-free Markdown renderer for chat messages.
///
/// Supports the subset the agent actually emits: paragraphs, ATX headings
/// (`#`..`######`), fenced code blocks (```), unordered (`- `/`* `) and
/// ordered (`1.`) lists with nesting, block quotes (`> `), horizontal rules,
/// and inline `**bold**`, `*italic*`, `` `code` ``, and `[text](url)` links.
///
/// Parsing is split from rendering so the block/inline logic is unit-testable
/// without a widget tree.

// ── Block model ──────────────────────────────────────────────────────────

sealed class MdBlock {
  const MdBlock();
}

class MdParagraph extends MdBlock {
  const MdParagraph(this.text);
  final String text;
}

class MdHeading extends MdBlock {
  const MdHeading(this.level, this.text);
  final int level;
  final String text;
}

class MdCode extends MdBlock {
  const MdCode(this.code, {this.language});
  final String code;
  final String? language;
}

class MdListItem extends MdBlock {
  const MdListItem(this.text, {required this.ordered, required this.depth, this.marker});
  final String text;
  final bool ordered;
  final int depth;
  final String? marker; // e.g. "1." for ordered
}

class MdQuote extends MdBlock {
  const MdQuote(this.text);
  final String text;
}

class MdDivider extends MdBlock {
  const MdDivider();
}

/// Parses [source] into an ordered list of blocks.
List<MdBlock> parseMarkdownBlocks(String source) {
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  final blocks = <MdBlock>[];
  final paragraph = <String>[];

  void flushParagraph() {
    if (paragraph.isEmpty) return;
    blocks.add(MdParagraph(paragraph.join(' ').trim()));
    paragraph.clear();
  }

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trim();

    // Fenced code block.
    final fence = RegExp(r'^```(.*)$').firstMatch(trimmed);
    if (fence != null) {
      flushParagraph();
      final lang = fence.group(1)?.trim();
      final code = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        code.add(lines[i]);
        i++;
      }
      blocks.add(MdCode(code.join('\n'),
          language: (lang == null || lang.isEmpty) ? null : lang));
      continue;
    }

    // Blank line ends a paragraph.
    if (trimmed.isEmpty) {
      flushParagraph();
      continue;
    }

    // Horizontal rule.
    if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
      flushParagraph();
      blocks.add(const MdDivider());
      continue;
    }

    // Heading.
    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      flushParagraph();
      blocks.add(MdHeading(heading.group(1)!.length, heading.group(2)!.trim()));
      continue;
    }

    // Block quote.
    if (trimmed.startsWith('> ') || trimmed == '>') {
      flushParagraph();
      blocks.add(MdQuote(trimmed.length > 1 ? trimmed.substring(2) : ''));
      continue;
    }

    // List item (unordered or ordered), with indentation → nesting depth.
    final indent = line.length - line.trimLeft().length;
    final ul = RegExp(r'^[-*+]\s+(.*)$').firstMatch(trimmed);
    final ol = RegExp(r'^(\d+)[.)]\s+(.*)$').firstMatch(trimmed);
    if (ul != null) {
      flushParagraph();
      blocks.add(MdListItem(ul.group(1)!,
          ordered: false, depth: indent ~/ 2));
      continue;
    }
    if (ol != null) {
      flushParagraph();
      blocks.add(MdListItem(ol.group(2)!,
          ordered: true, depth: indent ~/ 2, marker: '${ol.group(1)}.'));
      continue;
    }

    // Otherwise accumulate into the current paragraph.
    paragraph.add(trimmed);
  }
  flushParagraph();
  return blocks;
}

// ── Inline model ─────────────────────────────────────────────────────────

class MdInline {
  const MdInline(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.link,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool code;
  final String? link;
}

/// Parses inline spans within a single line/paragraph of Markdown.
List<MdInline> parseInline(String text) {
  final spans = <MdInline>[];
  final buf = StringBuffer();
  var i = 0;

  void flush({bool bold = false, bool italic = false}) {
    if (buf.isEmpty) return;
    spans.add(MdInline(buf.toString(), bold: bold, italic: italic));
    buf.clear();
  }

  while (i < text.length) {
    final rest = text.substring(i);

    // Inline code `...`.
    if (text[i] == '`') {
      final end = text.indexOf('`', i + 1);
      if (end > i) {
        flush();
        spans.add(MdInline(text.substring(i + 1, end), code: true));
        i = end + 1;
        continue;
      }
    }

    // Link [text](url).
    final link = RegExp(r'^\[([^\]]+)\]\(([^)]+)\)').firstMatch(rest);
    if (link != null) {
      flush();
      spans.add(MdInline(link.group(1)!, link: link.group(2)!));
      i += link.group(0)!.length;
      continue;
    }

    // Bold **...** or __...__.
    final bold = RegExp(r'^(\*\*|__)(.+?)\1').firstMatch(rest);
    if (bold != null) {
      flush();
      // Bold content may itself contain inline code/italic; keep it simple and
      // recurse for nested spans.
      for (final s in parseInline(bold.group(2)!)) {
        spans.add(MdInline(s.text,
            bold: true, italic: s.italic, code: s.code, link: s.link));
      }
      i += bold.group(0)!.length;
      continue;
    }

    // Italic *...* or _..._ (single marker, not part of bold).
    final italic = RegExp(r'^(\*|_)([^*_]+?)\1').firstMatch(rest);
    if (italic != null) {
      flush();
      spans.add(MdInline(italic.group(2)!, italic: true));
      i += italic.group(0)!.length;
      continue;
    }

    buf.write(text[i]);
    i++;
  }
  flush();
  return spans;
}

// ── Widget ───────────────────────────────────────────────────────────────

/// Renders Markdown [data] as themed, selectable rich text.
class MarkdownText extends StatefulWidget {
  const MarkdownText(this.data, {super.key, this.baseStyle, this.color});

  final String data;
  final TextStyle? baseStyle;
  final Color? color;

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final theme = Theme.of(context);
    final base = (widget.baseStyle ?? theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(color: widget.color);
    final blocks = parseMarkdownBlocks(widget.data);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
            child: _buildBlock(context, blocks[i], base),
          ),
      ],
    );
  }

  Widget _buildBlock(BuildContext context, MdBlock block, TextStyle base) {
    final theme = Theme.of(context);
    switch (block) {
      case MdParagraph(:final text):
        return SelectableText.rich(
          TextSpan(children: _inlineSpans(context, text, base)),
        );
      case MdHeading(:final level, :final text):
        final scale = switch (level) {
          1 => 1.5,
          2 => 1.3,
          3 => 1.15,
          _ => 1.05,
        };
        final style = base.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: (base.fontSize ?? 14) * scale,
        );
        return SelectableText.rich(
          TextSpan(children: _inlineSpans(context, text, style)),
        );
      case MdCode(:final code, :final language):
        return _CodeBlock(code: code, language: language);
      case MdQuote(:final text):
        return Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: theme.colorScheme.outlineVariant, width: 3),
            ),
          ),
          child: SelectableText.rich(
            TextSpan(
              children: _inlineSpans(
                context,
                text,
                base.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      case MdListItem(:final text, :final ordered, :final depth, :final marker):
        return Padding(
          padding: EdgeInsets.only(left: 4.0 + depth * 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 6),
                child: Text(
                  ordered ? (marker ?? '•') : '•',
                  style: base.copyWith(color: theme.colorScheme.outline),
                ),
              ),
              Expanded(
                child: SelectableText.rich(
                  TextSpan(children: _inlineSpans(context, text, base)),
                ),
              ),
            ],
          ),
        );
      case MdDivider():
        return Divider(color: theme.colorScheme.outlineVariant);
    }
  }

  List<InlineSpan> _inlineSpans(
      BuildContext context, String text, TextStyle base) {
    final theme = Theme.of(context);
    final codeBg = theme.colorScheme.surface;
    return [
      for (final s in parseInline(text))
        if (s.link != null)
          TextSpan(
            text: s.text,
            style: base.copyWith(
              color: theme.colorScheme.primary,
              decoration: TextDecoration.underline,
            ),
            recognizer: _linkRecognizer(s.link!),
          )
        else if (s.code)
          TextSpan(
            text: s.text,
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: codeBg,
              letterSpacing: 0,
            ),
          )
        else
          TextSpan(
            text: s.text,
            style: base.copyWith(
              fontWeight: s.bold ? FontWeight.w700 : null,
              fontStyle: s.italic ? FontStyle.italic : null,
            ),
          ),
    ];
  }

  TapGestureRecognizer _linkRecognizer(String url) {
    final r = TapGestureRecognizer()
      ..onTap = () {
        final uri = Uri.tryParse(url);
        if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
      };
    _recognizers.add(r);
    return r;
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, this.language});

  final String code;
  final String? language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (language != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              color: theme.colorScheme.surfaceContainerHighest,
              child: Text(
                language!,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.outline),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                code,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
