import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/task_service.dart';

void main() {
  group('TaskFilePathResult.parse', () {
    test('parses path and exists flag', () {
      final result = TaskFilePathResult.parse({
        'path': '/tmp/session.json',
        'exists': true,
      });
      expect(result.path, '/tmp/session.json');
      expect(result.exists, isTrue);
    });

    test('unwraps nested result', () {
      final result = TaskFilePathResult.parse({
        'result': {
          'path': '/var/log/task.log',
          'exists': false,
          'provider': 'glm',
        },
      });
      expect(result.path, '/var/log/task.log');
      expect(result.exists, isFalse);
      expect(result.provider, 'glm');
    });
  });
}
