import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/widgets/git_graph_dialog.dart';

void main() {
  test('GitGraphResult.fromJson parses commits, refs and hasMore', () {
    final result = GitGraphResult.fromJson({
      'commits': [
        {
          'hash': 'abcdef1234567890',
          'subject': 'Fix parser',
          'author': 'Dev',
          'authoredAtMs': 1700000000000,
          'refs': [{'kind': 'head', 'name': 'main'}],
          'parents': ['1234567890'],
          'files': ['lib/a.dart'],
        },
      ],
      'hasMore': true,
    });
    expect(result.hasMore, isTrue);
    expect(result.commits, hasLength(1));
    final c = result.commits.single;
    expect(c.shortHash, 'abcdef12');
    expect(c.subject, 'Fix parser');
    expect(c.refs, ['main']);
    expect(c.files, ['lib/a.dart']);
    expect(c.parents.length, 1);
  });
}
