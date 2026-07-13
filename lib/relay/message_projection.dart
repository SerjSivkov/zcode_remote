import 'models/chat_message.dart';

/// Mirrors the web client's snapshot projection: hide model-only / system
/// reminder user inputs and merge consecutive assistant messages in one turn.
List<ChatMessage> projectVisibleMessages(List<ChatMessage> raw) {
  final visible = <ChatMessage>[];
  for (final message in raw) {
    if (_isHiddenUserMessage(message)) continue;
    visible.add(message);
  }
  return _mergeConsecutiveAssistants(visible);
}

/// User messages injected for the model (goal continuation, system reminders)
/// are not shown in the web UI.
bool _isHiddenUserMessage(ChatMessage message) {
  if (message.role != ChatRole.user) return false;

  if (message.inputVisibility == 'model-only') return true;
  if (message.inputSource == 'goal-continuation') return true;

  final text = message.parts
      .whereType<TextPart>()
      .map((p) => p.text)
      .join('\n');
  return _isGoalContinuationReminder(text);
}

/// Web `Fu`: system-reminder payloads used for goal continuation.
bool _isGoalContinuationReminder(String text) {
  final trimmed = text.trimLeft();
  if (trimmed.startsWith('<system-reminder source="goal-continuation">')) {
    return true;
  }
  if (trimmed.startsWith('<system-reminder>')) {
    return trimmed.contains('Continue working toward the active session goal.') ||
        trimmed.contains('Current session goal state');
  }
  return false;
}

/// Web `Tc`: multiple assistant snapshot rows in one turn become one block.
List<ChatMessage> _mergeConsecutiveAssistants(List<ChatMessage> messages) {
  if (messages.length < 2) return messages;

  final merged = <ChatMessage>[];
  for (final message in messages) {
    if (message.role == ChatRole.assistant &&
        merged.isNotEmpty &&
        merged.last.role == ChatRole.assistant) {
      merged[merged.length - 1] =
          _mergeAssistantPair(merged.last, message);
    } else {
      merged.add(message);
    }
  }
  return merged;
}

ChatMessage _mergeAssistantPair(ChatMessage first, ChatMessage second) {
  return ChatMessage(
    messageId:
        second.messageId.isNotEmpty ? second.messageId : first.messageId,
    role: ChatRole.assistant,
    parts: [...first.parts, ...second.parts],
    createdAt: first.createdAt ?? second.createdAt,
    completedAt: second.completedAt ?? first.completedAt,
    model: second.model ?? first.model,
    inputVisibility: second.inputVisibility ?? first.inputVisibility,
    inputSource: second.inputSource ?? first.inputSource,
  );
}
