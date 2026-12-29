import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/widgets/todo_steps_card.dart';

void main() {
  test('TodoStep.fromJson parses status and filters empty text', () {
    final steps = TodoStep.fromJson([
      {'text': 'Read files', 'status': 'completed'},
      {'content': 'Apply patch', 'status': 'running'},
      {'title': ''},
    ]);
    expect(steps, hasLength(2));
    expect(steps[0].isCompleted, isTrue);
    expect(steps[1].isRunning, isTrue);
  });
}
