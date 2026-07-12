import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/utils/markdown.dart';

void main() {
  group('parseMarkdownBlocks', () {
    test('splits paragraphs on blank lines', () {
      final blocks = parseMarkdownBlocks('one\n\ntwo');
      expect(blocks, hasLength(2));
      expect(blocks[0], isA<MdParagraph>());
      expect((blocks[0] as MdParagraph).text, 'one');
      expect((blocks[1] as MdParagraph).text, 'two');
    });

    test('parses ATX headings with level', () {
      final blocks = parseMarkdownBlocks('# Title\n## Sub');
      expect((blocks[0] as MdHeading).level, 1);
      expect((blocks[0] as MdHeading).text, 'Title');
      expect((blocks[1] as MdHeading).level, 2);
    });

    test('parses fenced code block with language', () {
      final blocks = parseMarkdownBlocks('```dart\nvoid main() {}\n```');
      final code = blocks.single as MdCode;
      expect(code.language, 'dart');
      expect(code.code, 'void main() {}');
    });

    test('parses unordered and ordered list items with depth', () {
      final blocks = parseMarkdownBlocks('- a\n  - b\n1. first');
      final items = blocks.whereType<MdListItem>().toList();
      expect(items, hasLength(3));
      expect(items[0].ordered, isFalse);
      expect(items[0].depth, 0);
      expect(items[1].depth, 1);
      expect(items[2].ordered, isTrue);
      expect(items[2].marker, '1.');
    });

    test('parses block quote and horizontal rule', () {
      final blocks = parseMarkdownBlocks('> quoted\n\n---');
      expect(blocks[0], isA<MdQuote>());
      expect((blocks[0] as MdQuote).text, 'quoted');
      expect(blocks[1], isA<MdDivider>());
    });
  });

  group('parseInline', () {
    test('bold, italic and code spans', () {
      final spans = parseInline('a **b** c *d* `e`');
      final bold = spans.firstWhere((s) => s.bold);
      expect(bold.text, 'b');
      final italic = spans.firstWhere((s) => s.italic);
      expect(italic.text, 'd');
      final code = spans.firstWhere((s) => s.code);
      expect(code.text, 'e');
    });

    test('links carry the url', () {
      final spans = parseInline('see [docs](https://x.dev) now');
      final link = spans.firstWhere((s) => s.link != null);
      expect(link.text, 'docs');
      expect(link.link, 'https://x.dev');
    });

    test('inline code preserves special chars verbatim', () {
      final spans = parseInline('use `a*b_c` here');
      final code = spans.firstWhere((s) => s.code);
      expect(code.text, 'a*b_c');
    });

    test('plain text yields a single span', () {
      final spans = parseInline('just text');
      expect(spans, hasLength(1));
      expect(spans.single.text, 'just text');
      expect(spans.single.bold, isFalse);
    });
  });
}
