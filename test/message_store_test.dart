import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/message_store.dart';
import 'package:zcode_remote/relay/models/chat_message.dart';

void main() {
  // Delta shapes mirror the reconstructed session.event payloads:
  //   text_delta:      {kind:'text_delta', delta, assistantMessageId}
  //   reasoning_delta: {kind:'reasoning_delta', delta}
  //   tool:            {toolCallId, toolName, kind|state.status, ...}
  Map<String, dynamic> event(Map<String, dynamic> payload) => {'payload': payload};

  group('MessageStore snapshot', () {
    test('seeds messages from a snapshot', () {
      final store = MessageStore();
      store.applySnapshot({
        'messages': [
          {
            'info': {'messageId': 'm1', 'role': 'user'},
            'parts': [
              {'type': 'text', 'text': 'hi'},
            ],
          },
        ],
      });
      expect(store.messages, hasLength(1));
      expect(store.messages.first.role, ChatRole.user);
    });
  });

  group('text_delta accumulation', () {
    test('appends text chunks by assistantMessageId (concatenation)', () {
      final store = MessageStore();
      store.applySessionEvent(event({
        'kind': 'text_delta',
        'assistantMessageId': 'a1',
        'delta': 'Hel',
      }));
      store.applySessionEvent(event({
        'kind': 'text_delta',
        'assistantMessageId': 'a1',
        'delta': 'lo',
      }));

      final msgs = store.messages;
      expect(msgs, hasLength(1));
      expect(msgs.first.role, ChatRole.assistant);
      final text = msgs.first.parts.whereType<TextPart>().single;
      expect(text.text, 'Hello');
    });

    test('ignores empty deltas', () {
      final store = MessageStore();
      final mutated = store.applySessionEvent(event({
        'kind': 'text_delta',
        'assistantMessageId': 'a1',
        'delta': '',
      }));
      expect(mutated, isFalse);
      expect(store.messages, isEmpty);
    });
  });

  group('reasoning_delta accumulation', () {
    test('appends reasoning to the last assistant message', () {
      final store = MessageStore();
      store.applySessionEvent(event({
        'kind': 'text_delta',
        'assistantMessageId': 'a1',
        'delta': 'answer',
      }));
      store.applySessionEvent(event({
        'kind': 'reasoning_delta',
        'delta': 'think ',
      }));
      store.applySessionEvent(event({
        'kind': 'reasoning_delta',
        'delta': 'more',
      }));

      final parts = store.messages.single.parts;
      final reasoning = parts.whereType<ReasoningPart>().single;
      expect(reasoning.text, 'think more');
      // Reasoning renders before text.
      expect(parts.first, isA<ReasoningPart>());
      expect(parts.last, isA<TextPart>());
    });
  });

  group('tool upsert', () {
    test('creates then updates a tool part by toolCallId', () {
      final store = MessageStore();
      store.applySessionEvent(event({
        'toolCallId': 't1',
        'toolName': 'Bash',
        'kind': 'start',
        'assistantMessageId': 'a1',
      }));
      var tool = store.messages.single.parts.whereType<ToolPart>().single;
      expect(tool.toolName, 'Bash');
      expect(tool.status, ToolStatus.running);

      store.applySessionEvent(event({
        'toolCallId': 't1',
        'kind': 'complete',
        'assistantMessageId': 'a1',
        'state': {'status': 'completed', 'output': 'ok'},
      }));
      tool = store.messages.single.parts.whereType<ToolPart>().single;
      expect(tool.status, ToolStatus.completed);
      expect(tool.output, 'ok');
      // Still a single tool part (upsert, not append).
      expect(store.messages.single.parts.whereType<ToolPart>(), hasLength(1));
    });
  });

  group('snapshot then delta', () {
    test('appends a delta onto a snapshot-seeded assistant message', () {
      final store = MessageStore();
      store.applySnapshot({
        'messages': [
          {
            'info': {'messageId': 'a1', 'role': 'assistant'},
            'parts': [
              {'type': 'text', 'text': 'Start'},
            ],
          },
        ],
      });
      store.applySessionEvent(event({
        'kind': 'text_delta',
        'assistantMessageId': 'a1',
        'delta': ' end',
      }));
      final text = store.messages.single.parts.whereType<TextPart>().single;
      expect(text.text, 'Start end');
    });
  });
  test('prependOlderMessages adds earlier history without duplicates', () {
    final store = MessageStore();
    store.applySnapshot({
      'messages': [
        {
          'info': {'messageId': 'm2', 'role': 'assistant'},
          'parts': [{'type': 'text', 'text': 'Newer'}],
        },
      ],
    });
    store.prependOlderMessages([
      ChatMessage(
        messageId: 'm1',
        role: ChatRole.user,
        parts: [TextPart('Older')],
      ),
      ChatMessage(
        messageId: 'm2',
        role: ChatRole.assistant,
        parts: [TextPart('Duplicate')],
      ),
    ]);
    expect(store.messages.map((m) => m.messageId).toList(), ['m1', 'm2']);
    expect(store.messages.first.parts.whereType<TextPart>().single.text, 'Older');
  });
}
