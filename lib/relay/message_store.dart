import 'ipc_codec.dart';
import 'message_projection.dart';
import 'models/chat_message.dart';
import 'models/tool_diff.dart';

/// Accumulates chat messages incrementally from the session event stream.
///
/// Two inputs:
///  * [applySnapshot] — replaces all messages from a `snapshot` event.
///  * [applySessionEvent] — mutates in place from a `session.event` delta.
///
/// Delta semantics (reconstructed from the web client and confirmed by its
/// `DSt`/`Vpe` handlers):
///  * `payload.kind == "text_delta"` with `assistantMessageId` → append
///    `payload.delta` to that message's text part (concatenation).
///  * `payload.kind == "reasoning_delta"` → append `payload.delta` to the last
///    assistant message's reasoning part.
///  * `payload.toolCallId` present → upsert a tool part on the owning message
///    (by `messageId`, else the last assistant message), updating its status.
///  * `type == "tool.updated"` → update an existing tool part's status.
///
/// A periodic snapshot reconcile in [ChatCubit] self-heals any drift, so the
/// reducer favours simplicity over perfectly mirroring every internal rule.
class MessageStore {
  final List<_MsgBuilder> _messages = [];
  final Map<String, _MsgBuilder> _byId = {};
  int _synthCounter = 0;

  /// Immutable snapshot for the UI (projected like the web client).
  List<ChatMessage> get messages => projectVisibleMessages(
        _messages.map((m) => m.build()).where((m) => !m.isEmpty).toList(),
      );

  bool get isEmpty => _messages.isEmpty;

  void applySnapshot(Object? snapshot) {
    _messages.clear();
    _byId.clear();
    for (final msg in parseSnapshotMessages(snapshot)) {
      final b = _MsgBuilder.fromMessage(msg);
      _messages.add(b);
      if (msg.messageId.isNotEmpty) _byId[msg.messageId] = b;
    }
  }

  /// Prepends older history messages (web `conversationRowsRangeV4` /
  /// `historyFirst`), deduplicating by messageId while preserving order.
  void prependOlderMessages(List<ChatMessage> older) {
    for (final msg in older) {
      if (msg.isEmpty) continue;
      if (msg.messageId.isNotEmpty && _byId.containsKey(msg.messageId)) {
        continue;
      }
      final b = _MsgBuilder.fromMessage(msg);
      _messages.insert(0, b);
      if (msg.messageId.isNotEmpty) _byId[msg.messageId] = b;
    }
  }

  /// Optimistic local user message while sendPrompt is in flight.
  void appendUserMessage(String text, {String? messageId}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final id = messageId ?? 'local_${DateTime.now().microsecondsSinceEpoch}';
    if (_byId.containsKey(id)) return;
    final msg = ChatMessage(
      messageId: id,
      role: ChatRole.user,
      parts: [TextPart(trimmed)],
      createdAt: DateTime.now(),
    );
    final b = _MsgBuilder.fromMessage(msg);
    _messages.add(b);
    _byId[id] = b;
  }

  /// Applies one `session.event`. Returns true if it mutated any message.
  bool applySessionEvent(Map<String, dynamic> event) {
    final payload = asStringKeyedMap(event['payload']);
    if (payload == null) return false;

    final kind = payload['kind'];
    final delta = payload['delta'];

    if (kind == 'text_delta' && delta is String && delta.isNotEmpty) {
      final id = payload['assistantMessageId'] as String?;
      _appendText(id, delta);
      return true;
    }

    if (kind == 'reasoning_delta' && delta is String && delta.isNotEmpty) {
      _appendReasoning(delta);
      return true;
    }

    final toolCallId = payload['toolCallId'] as String?;
    if (toolCallId != null && toolCallId.isNotEmpty) {
      _upsertTool(payload, toolCallId);
      return true;
    }

    return false;
  }

  void _appendText(String? messageId, String delta) {
    final target = _assistantTarget(messageId);
    final part = target.textPart();
    part.text += delta;
  }

  void _appendReasoning(String delta) {
    final target = _assistantTarget(null);
    final part = target.reasoningPart();
    part.text += delta;
  }

  void _upsertTool(Map<String, dynamic> payload, String toolCallId) {
    final messageId = payload['messageId'] as String? ??
        payload['assistantMessageId'] as String?;
    final target = _assistantTarget(messageId);

    final toolName =
        payload['toolName'] as String? ?? payload['tool'] as String? ?? 'tool';
    final status = _statusFromPayload(payload);
    final input = _rawInput(payload);
    final inputSummary = _inputSummary(payload);
    final output = _output(payload);
    final diff = (input != null || output != null)
        ? buildToolDiff(toolName, input, output)
        : null;

    final existing = target.tools[toolCallId];
    if (existing == null) {
      target.tools[toolCallId] = _ToolBuilder(
        callId: toolCallId,
        toolName: toolName,
        status: status ?? ToolStatus.running,
        inputSummary: inputSummary,
        output: output,
        diff: diff,
      );
      target.toolOrder.add(toolCallId);
    } else {
      existing.status = status ?? existing.status;
      if (toolName != 'tool') existing.toolName = toolName;
      if (inputSummary != null) existing.inputSummary = inputSummary;
      if (output != null) existing.output = output;
      if (diff != null) existing.diff = diff;
    }
  }

  /// Finds the assistant message to mutate: by [messageId] if known, else the
  /// last assistant message, creating a synthetic one if none exists yet.
  _MsgBuilder _assistantTarget(String? messageId) {
    if (messageId != null && messageId.isNotEmpty) {
      final existing = _byId[messageId];
      if (existing != null) return existing;
      final b = _MsgBuilder(messageId: messageId, role: ChatRole.assistant);
      _messages.add(b);
      _byId[messageId] = b;
      return b;
    }

    for (var i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].role == ChatRole.assistant) return _messages[i];
    }

    final synthId = '_synthetic_${_synthCounter++}';
    final b = _MsgBuilder(messageId: synthId, role: ChatRole.assistant);
    _messages.add(b);
    _byId[synthId] = b;
    return b;
  }

  static ToolStatus? _statusFromPayload(Map<String, dynamic> payload) {
    // Raw tool events use `kind` (progress/…) or a `state.status`; live
    // `tool.updated` uses kind=progress → treat as running.
    final state = payload['state'];
    if (state is Map<String, dynamic>) {
      final s = toolStatusFrom(state['status'] as String?);
      if (s != ToolStatus.unknown) return s;
    }
    switch (payload['kind']) {
      case 'progress':
      case 'start':
        return ToolStatus.running;
      case 'complete':
      case 'completed':
        return ToolStatus.completed;
      case 'error':
        return ToolStatus.error;
      default:
        return null;
    }
  }

  static String? _inputSummary(Map<String, dynamic> payload) {
    final input = payload['input'];
    if (input is Map<String, dynamic>) {
      for (final key in const [
        'command',
        'file_path',
        'path',
        'pattern',
        'query',
      ]) {
        final v = input[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
    }
    return null;
  }

  /// Raw input map for diff computation (`input` or `state.input`).
  static Object? _rawInput(Map<String, dynamic> payload) {
    final direct = payload['input'];
    if (direct is Map<String, dynamic>) return direct;
    final state = payload['state'];
    if (state is Map<String, dynamic>) return state['input'];
    return null;
  }

  static String? _output(Map<String, dynamic> payload) {
    final state = payload['state'];
    if (state is Map<String, dynamic>) {
      final o = state['output'];
      if (o is String) return o;
    }
    return null;
  }
}

/// Mutable message under construction.
class _MsgBuilder {
  _MsgBuilder({
    required this.messageId,
    required this.role,
    this.createdAt,
    this.completedAt,
    this.model,
    this.feedback,
  });

  factory _MsgBuilder.fromMessage(ChatMessage m) {
    final b = _MsgBuilder(
      messageId: m.messageId,
      role: m.role,
      createdAt: m.createdAt,
      completedAt: m.completedAt,
      model: m.model,
      feedback: m.feedback,
    );
    // Preserve ordered parts from the snapshot.
    for (final p in m.parts) {
      switch (p) {
        case TextPart(:final text):
          b.textPart().text = text;
        case ReasoningPart(:final text):
          b.reasoningPart().text = text;
        case ToolPart():
          b.tools[p.callId] = _ToolBuilder(
            callId: p.callId,
            toolName: p.toolName,
            status: p.status,
            inputSummary: p.inputSummary,
            output: p.output,
            diff: p.diff,
          );
          b.toolOrder.add(p.callId);
      }
    }
    b._snapshotParts = m.parts;
    return b;
  }

  final String messageId;
  final ChatRole role;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final String? model;
  final String? feedback;

  _TextBuilder? _text;
  _TextBuilder? _reasoning;
  final Map<String, _ToolBuilder> tools = {};
  final List<String> toolOrder = [];

  /// When built purely from a snapshot with no deltas yet, keep original order.
  List<ChatPart>? _snapshotParts;
  bool _mutated = false;

  _TextBuilder textPart() {
    _mutated = true;
    return _text ??= _TextBuilder();
  }

  _TextBuilder reasoningPart() {
    _mutated = true;
    return _reasoning ??= _TextBuilder();
  }

  ChatMessage build() {
    // If untouched since snapshot, return its original ordered parts.
    if (!_mutated && _snapshotParts != null) {
      return ChatMessage(
        messageId: messageId,
        role: role,
        parts: _snapshotParts!,
        createdAt: createdAt,
        completedAt: completedAt,
        model: model,
        feedback: feedback,
      );
    }

    final parts = <ChatPart>[];
    if (_reasoning != null && _reasoning!.text.isNotEmpty) {
      parts.add(ReasoningPart(_reasoning!.text));
    }
    for (final id in toolOrder) {
      final t = tools[id]!;
      parts.add(ToolPart(
        callId: t.callId,
        toolName: t.toolName,
        status: t.status,
        inputSummary: t.inputSummary,
        output: t.output,
        diff: t.diff,
      ));
    }
    if (_text != null && _text!.text.isNotEmpty) {
      parts.add(TextPart(_text!.text));
    }
    return ChatMessage(
      messageId: messageId,
      role: role,
      parts: parts,
      createdAt: createdAt,
      completedAt: completedAt,
      model: model,
      feedback: feedback,
    );
  }
}

class _TextBuilder {
  String text = '';
}

class _ToolBuilder {
  _ToolBuilder({
    required this.callId,
    required this.toolName,
    required this.status,
    this.inputSummary,
    this.output,
    this.diff,
  });

  final String callId;
  String toolName;
  ToolStatus status;
  String? inputSummary;
  String? output;
  ToolDiff? diff;
}
