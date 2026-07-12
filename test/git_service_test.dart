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
}
