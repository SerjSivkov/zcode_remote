import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/git_service.dart';

void main() {
  group('GitService.parseBranches', () {
    test('parses string and object branch entries', () {
      final result = GitService.parseBranches({
        'currentBranch': 'master',
        'branches': [
          'master',
          {'name': 'feature/x', 'isCurrent': false},
        ],
      });
      expect(result.effectiveCurrent, 'master');
      expect(result.branches, hasLength(2));
      expect(result.branches.first.isCurrent, isTrue);
      expect(result.branches.last.name, 'feature/x');
    });

    test('falls back to isCurrent when currentBranch missing', () {
      final result = GitService.parseBranches({
        'branches': [
          {'name': 'dev', 'isCurrent': true},
          {'name': 'main'},
        ],
      });
      expect(result.effectiveCurrent, 'dev');
    });

    test('parses currentBranchName and localBranches aliases', () {
      final result = GitService.parseBranches({
        'currentBranchName': 'main',
        'localBranches': ['main', 'feature/x'],
      });
      expect(result.effectiveCurrent, 'main');
      expect(result.branches, hasLength(2));
      expect(result.branches.first.isCurrent, isTrue);
    });

    test('parses a bare branch list', () {
      final result = GitService.parseBranches(['main', 'dev']);
      expect(result.branches.map((b) => b.name), ['main', 'dev']);
    });
  });

  group('GitService.parseChanges', () {
    test('parses a list of change objects', () {
      final changes = GitService.parseChanges([
        {
          'path': 'lib/screens/chat_screen.dart',
          'workspaceRelativePath': 'lib/screens/chat_screen.dart',
          'added': 1063,
          'removed': 320,
        },
        {
          'path': 'lib/l10n/app_en.arb',
          'workspaceRelativePath': 'lib/l10n/app_en.arb',
          'additions': 29,
          'deletions': 1,
        },
      ]);
      expect(changes, hasLength(2));
      expect(changes.first.fileName, 'chat_screen.dart');
      expect(changes.first.directory, 'lib/screens/');
      expect(changes.first.added, 1063);
      expect(changes.first.removed, 320);
      expect(changes.last.added, 29);
      expect(changes.last.removed, 1);
    });

    test('parses wrapped changes array from refresh payload', () {
      final result = GitService.parseRefreshResult({
        'unstagedChanges': [
          {'path': 'a.dart', 'added': 5, 'removed': 0},
        ],
        'stagedChanges': [
          {'path': 'b.dart', 'added': 1, 'removed': 2},
        ],
      });
      expect(result.unstagedChanges.single.path, 'a.dart');
      expect(result.stagedChanges.single.path, 'b.dart');
    });
  });
}
