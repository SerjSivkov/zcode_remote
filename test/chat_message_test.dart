import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/chat_message.dart';

void main() {
  // Fixtures mirror the real `snapshot.messages` shape verified live:
  // each message has {info:{messageId, role, time, model}, parts:[...]},
  // parts of type text / reasoning / tool / step-start / step-finish.
  group('parseSnapshotMessages', () {
    test('parses roles, text, reasoning and tool parts', () {
      final snapshot = {
        'messages': [
          {
            'info': {
              'messageId': 'msg_1',
              'role': 'user',
              'time': {'created': 1783847705314},
            },
            'parts': [
              {'type': 'text', 'text': 'Hello agent'},
            ],
          },
          {
            'info': {
              'messageId': 'msg_2',
              'role': 'assistant',
              'time': {'created': 1783847705318, 'completed': 1783847741858},
              'model': {'modelId': 'claude-opus-4-8'},
            },
            'parts': [
              {'type': 'step-start'},
              {'type': 'reasoning', 'text': 'Thinking about it'},
              {
                'type': 'tool',
                'callId': 'toolu_1',
                'tool': 'Bash',
                'state': {
                  'status': 'completed',
                  'input': {'command': 'ls -la'},
                  'output': 'total 0',
                },
              },
              {'type': 'text', 'text': 'Done'},
              {'type': 'step-finish', 'reason': 'tool-calls'},
            ],
          },
        ],
      };

      final messages = parseSnapshotMessages(snapshot);
      expect(messages, hasLength(2));

      final user = messages[0];
      expect(user.role, ChatRole.user);
      expect(user.parts, hasLength(1));
      expect((user.parts.first as TextPart).text, 'Hello agent');

      final assistant = messages[1];
      expect(assistant.role, ChatRole.assistant);
      expect(assistant.model, 'claude-opus-4-8');
      // step-start / step-finish are dropped; reasoning/tool/text kept.
      expect(assistant.parts, hasLength(3));
      expect(assistant.parts[0], isA<ReasoningPart>());
      expect(assistant.parts[1], isA<ToolPart>());
      expect(assistant.parts[2], isA<TextPart>());

      final tool = assistant.parts[1] as ToolPart;
      expect(tool.toolName, 'Bash');
      expect(tool.status, ToolStatus.completed);
      expect(tool.inputSummary, 'ls -la');
      expect(tool.output, 'total 0');
    });

    test('drops empty messages and empty text parts', () {
      final snapshot = {
        'messages': [
          {
            'info': {'messageId': 'm', 'role': 'assistant'},
            'parts': [
              {'type': 'text', 'text': '   '},
              {'type': 'step-start'},
            ],
          },
        ],
      };
      expect(parseSnapshotMessages(snapshot), isEmpty);
    });

    test('returns empty for malformed input', () {
      expect(parseSnapshotMessages(null), isEmpty);
      expect(parseSnapshotMessages({'messages': 'nope'}), isEmpty);
      expect(parseSnapshotMessages({}), isEmpty);
    });
  });
}
