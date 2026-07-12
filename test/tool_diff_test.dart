import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/tool_diff.dart';

void main() {
  group('diffLines (LCS line diff)', () {
    test('marks changed lines, keeps surrounding context', () {
      final lines = diffLines(
        'alpha\nbeta\ngamma',
        'alpha\nBETA\ngamma',
      );
      expect(lines.map((l) => l.kind).toList(), [
        DiffLineKind.context, // alpha
        DiffLineKind.removed, // beta
        DiffLineKind.added, // BETA
        DiffLineKind.context, // gamma
      ]);
      expect(lines[1].text, 'beta');
      expect(lines[2].text, 'BETA');
    });

    test('pure insertion is all additions', () {
      final lines = diffLines('one\ntwo', 'one\nnew\ntwo');
      expect(lines.where((l) => l.kind == DiffLineKind.added).map((l) => l.text),
          ['new']);
      expect(lines.where((l) => l.kind == DiffLineKind.removed), isEmpty);
    });

    test('pure deletion is all removals', () {
      final lines = diffLines('a\nb\nc', 'a\nc');
      expect(
          lines.where((l) => l.kind == DiffLineKind.removed).map((l) => l.text),
          ['b']);
    });

    test('empty old text yields only additions', () {
      final lines = diffLines('', 'x\ny');
      expect(lines.every((l) => l.kind == DiffLineKind.added), isTrue);
      expect(lines, hasLength(2));
    });
  });

  group('buildToolDiff', () {
    test('Edit tool old_string/new_string produces a diff', () {
      final diff = buildToolDiff(
        'Edit',
        {
          'file_path': '/lib/main.dart',
          'old_string': 'return 1;',
          'new_string': 'return 2;',
        },
        null,
      );
      expect(diff, isNotNull);
      expect(diff!.filePath, '/lib/main.dart');
      expect(diff.added, 1);
      expect(diff.removed, 1);
    });

    test('camelCase edit keys are accepted', () {
      final diff = buildToolDiff(
        'edit',
        {'filePath': 'a.txt', 'oldString': 'x', 'newString': 'y'},
        null,
      );
      expect(diff, isNotNull);
      expect(diff!.filePath, 'a.txt');
    });

    test('MultiEdit concatenates edits with hunk separators', () {
      final diff = buildToolDiff(
        'MultiEdit',
        {
          'file_path': 'f.dart',
          'edits': [
            {'old_string': 'a', 'new_string': 'A'},
            {'old_string': 'b', 'new_string': 'B'},
          ],
        },
        null,
      );
      expect(diff, isNotNull);
      expect(diff!.lines.any((l) => l.kind == DiffLineKind.hunk), isTrue);
      expect(diff.added, 2);
      expect(diff.removed, 2);
    });

    test('Write tool shows whole content as additions', () {
      final diff = buildToolDiff(
        'Write',
        {'file_path': 'new.txt', 'content': 'line1\nline2'},
        null,
      );
      expect(diff, isNotNull);
      expect(diff!.removed, 0);
      expect(diff.added, 2);
    });

    test('non-edit tool without diff data returns null', () {
      final diff = buildToolDiff('Bash', {'command': 'ls'}, 'total 0');
      expect(diff, isNull);
    });

    test('falls back to unified diff in output', () {
      const patch = '--- a/f.txt\n+++ b/f.txt\n'
          '@@ -1,2 +1,2 @@\n old\n-gone\n+added\n';
      final diff = buildToolDiff('Bash', {'command': 'git diff'}, patch);
      expect(diff, isNotNull);
      expect(diff!.filePath, 'f.txt');
      expect(diff.added, 1);
      expect(diff.removed, 1);
    });
  });

  group('parseUnifiedDiff', () {
    test('parses hunks, additions, removals, context', () {
      const patch = 'diff --git a/x b/x\n'
          '--- a/x\n+++ b/x\n'
          '@@ -1,3 +1,3 @@\n'
          ' keep\n-old line\n+new line\n keep2\n';
      final diff = parseUnifiedDiff(patch);
      expect(diff, isNotNull);
      expect(diff!.filePath, 'x');
      final kinds = diff.lines.map((l) => l.kind).toList();
      expect(kinds, contains(DiffLineKind.hunk));
      expect(diff.added, 1);
      expect(diff.removed, 1);
    });

    test('returns null for plain text with no hunks', () {
      expect(parseUnifiedDiff('just some output\nno diff here'), isNull);
    });
  });
}
