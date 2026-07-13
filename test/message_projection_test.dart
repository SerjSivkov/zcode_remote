import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/message_projection.dart';
import 'package:zcode_remote/relay/models/chat_message.dart';

void main() {
  group('projectVisibleMessages', () {
    test('hides model-only goal continuation user messages', () {
      final visible = projectVisibleMessages([
        ChatMessage(
          messageId: 'u1',
          role: ChatRole.user,
          parts: const [TextPart('Сделай пункт 1. Поправь проблему')],
          inputVisibility: 'model-only',
          inputSource: 'goal-continuation',
        ),
        ChatMessage(
          messageId: 'a1',
          role: ChatRole.assistant,
          parts: const [TextPart('Готово.')],
        ),
      ]);

      expect(visible, hasLength(1));
      expect(visible.single.role, ChatRole.assistant);
    });

    test('hides system-reminder goal continuation text', () {
      final visible = projectVisibleMessages([
        ChatMessage(
          messageId: 'u1',
          role: ChatRole.user,
          parts: const [
            TextPart(
              '<system-reminder source="goal-continuation">\n'
              'Continue working toward the active session goal.\n'
              '</system-reminder>',
            ),
          ],
        ),
        const ChatMessage(
          messageId: 'u2',
          role: ChatRole.user,
          parts: [TextPart('Real user prompt')],
        ),
        const ChatMessage(
          messageId: 'a1',
          role: ChatRole.assistant,
          parts: [TextPart('Done')],
        ),
      ]);

      expect(visible.where((m) => m.role == ChatRole.user), hasLength(1));
      expect(
        (visible.firstWhere((m) => m.role == ChatRole.user).parts.first
                as TextPart)
            .text,
        'Real user prompt',
      );
    });

    test('merges consecutive assistant messages into one turn block', () {
      final visible = projectVisibleMessages([
        const ChatMessage(
          messageId: 'u1',
          role: ChatRole.user,
          parts: [TextPart('Fix it')],
        ),
        const ChatMessage(
          messageId: 'a1',
          role: ChatRole.assistant,
          parts: [TextPart('Working...')],
        ),
        const ChatMessage(
          messageId: 'a2',
          role: ChatRole.assistant,
          parts: [TextPart('Done.')],
        ),
      ]);

      expect(visible, hasLength(2));
      expect(visible.last.role, ChatRole.assistant);
      expect(visible.last.parts.whereType<TextPart>(), hasLength(2));
      expect(visible.last.changedFiles, isEmpty);
    });
  });
}
