import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../ipc_codec.dart';
import 'tool_diff.dart';

/// Author of a chat message.
enum ChatRole { user, assistant, system, unknown }

ChatRole chatRoleFrom(String? raw) {
  switch (raw) {
    case 'user':
      return ChatRole.user;
    case 'assistant':
      return ChatRole.assistant;
    case 'system':
      return ChatRole.system;
    default:
      return ChatRole.unknown;
  }
}

/// A rendered piece of a message. Mirrors an entry of `message.parts`.
///
/// Part `type`s seen live: `text`, `reasoning`, `tool`, `step-start`,
/// `step-finish`. We model the ones worth rendering and ignore step markers.
sealed class ChatPart extends Equatable {
  const ChatPart();

  static ChatPart? fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'text':
        final text = (json['text'] as String? ?? '').trim();
        return text.isEmpty ? null : TextPart(text);
      case 'reasoning':
        final text = (json['text'] as String? ?? '').trim();
        return text.isEmpty ? null : ReasoningPart(text);
      case 'tool':
        return ToolPart.fromJson(json);
      default:
        // step-start / step-finish / unknown: nothing to render.
        return null;
    }
  }
}

/// Plain assistant/user text.
class TextPart extends ChatPart {
  const TextPart(this.text);
  final String text;
  @override
  List<Object?> get props => [text];
}

/// Model reasoning ("thinking") text.
class ReasoningPart extends ChatPart {
  const ReasoningPart(this.text);
  final String text;
  @override
  List<Object?> get props => [text];
}

/// Execution status of a tool call.
enum ToolStatus { pending, running, completed, error, unknown }

ToolStatus toolStatusFrom(String? raw) {
  switch (raw) {
    case 'pending':
      return ToolStatus.pending;
    case 'running':
      return ToolStatus.running;
    case 'completed':
      return ToolStatus.completed;
    case 'error':
      return ToolStatus.error;
    default:
      return ToolStatus.unknown;
  }
}

/// A tool call and its state (`state.status/input/output`).
class ToolPart extends ChatPart {
  const ToolPart({
    required this.callId,
    required this.toolName,
    required this.status,
    this.inputSummary,
    this.output,
    this.diff,
  });

  final String callId;
  final String toolName;
  final ToolStatus status;

  /// Compact one-line summary of the tool input (best-effort).
  final String? inputSummary;

  /// Tool output text, when available.
  final String? output;

  /// Highlightable file diff, when the tool represents an edit/write/patch.
  final ToolDiff? diff;

  static ToolPart fromJson(Map<String, dynamic> json) {
    final state = json['state'];
    final stateMap = state is Map<String, dynamic> ? state : const {};
    final toolName = json['tool'] as String? ?? 'tool';
    final input = stateMap['input'];
    final output = _asText(stateMap['output']);
    return ToolPart(
      callId: json['callId'] as String? ?? '',
      toolName: toolName,
      status: toolStatusFrom(stateMap['status'] as String?),
      inputSummary: _summarizeInput(input),
      output: output,
      diff: buildToolDiff(toolName, input, output),
    );
  }

  static String? _summarizeInput(Object? input) {
    if (input == null) return null;
    if (input is Map<String, dynamic>) {
      if (input.isEmpty) return null;
      // Prefer a few common, human-friendly keys.
      for (final key in const [
        'command',
        'file_path',
        'path',
        'pattern',
        'query',
        'skill',
        'description',
      ]) {
        final v = input[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      final encoded = jsonEncode(input);
      return encoded.length > 120 ? '${encoded.substring(0, 117)}…' : encoded;
    }
    return input.toString();
  }

  static String? _asText(Object? output) {
    if (output == null) return null;
    if (output is String) return output;
    return jsonEncode(output);
  }

  @override
  List<Object?> get props =>
      [callId, toolName, status, inputSummary, output, diff];
}

/// A full chat message: metadata + rendered parts.
class ChatMessage extends Equatable {
  const ChatMessage({
    required this.messageId,
    required this.role,
    required this.parts,
    this.createdAt,
    this.completedAt,
    this.model,
    this.inputVisibility,
    this.inputSource,
    this.feedback,
  });

  final String messageId;
  final ChatRole role;
  final List<ChatPart> parts;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final String? model;

  /// When `model-only`, the web UI hides this user message from the thread.
  final String? inputVisibility;

  /// e.g. `goal-continuation` for auto-injected continuation prompts.
  final String? inputSource;

  /// Assistant turn feedback: `like` or `dislike`.
  final String? feedback;

  bool get isEmpty => parts.isEmpty;

  /// Files touched by this message's tool calls, aggregated from tool diffs.
  /// One entry per file path, with summed add/remove counts and the diffs.
  List<ChangedFile> get changedFiles {
    final byPath = <String, ChangedFile>{};
    final order = <String>[];
    for (final p in parts) {
      if (p is! ToolPart) continue;
      final diff = p.diff;
      if (diff == null || diff.isEmpty) continue;
      final path = diff.filePath ?? p.inputSummary ?? p.toolName;
      final existing = byPath[path];
      if (existing == null) {
        order.add(path);
        byPath[path] = ChangedFile(path: path, diffs: [diff]);
      } else {
        existing.diffs.add(diff);
      }
    }
    return [for (final path in order) byPath[path]!];
  }

  static ChatMessage fromJson(Map<String, dynamic> json) {
    final info = json['info'];
    final infoMap = info is Map<String, dynamic> ? info : const {};
    final time = infoMap['time'];
    final timeMap = time is Map<String, dynamic> ? time : const {};
    DateTime? ms(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;

    final model = infoMap['model'];
    final modelId =
        model is Map<String, dynamic> ? model['modelId'] as String? : null;

    final rawParts = json['parts'];
    final parts = <ChatPart>[];
    if (rawParts is List) {
      for (final p in rawParts) {
        if (p is Map<String, dynamic>) {
          final part = ChatPart.fromJson(p);
          if (part != null) parts.add(part);
        }
      }
    }

    return ChatMessage(
      messageId: infoMap['messageId'] as String? ?? '',
      role: chatRoleFrom(infoMap['role'] as String?),
      parts: parts,
      createdAt: ms(timeMap['created']),
      completedAt: ms(timeMap['completed']),
      model: modelId,
      inputVisibility: infoMap['inputVisibility'] as String?,
      inputSource: infoMap['inputSource'] as String?,
      feedback: _parseFeedback(infoMap['feedback']),
    );
  }

  static String? _parseFeedback(Object? raw) {
    if (raw is String) {
      final v = raw.trim();
      if (v == 'like' || v == 'dislike') return v;
    }
    if (raw is Map<String, dynamic>) {
      final kind = raw['kind'] as String? ?? raw['value'] as String?;
      if (kind == 'like' || kind == 'dislike') return kind;
    }
    return null;
  }

  @override
  List<Object?> get props => [
        messageId,
        role,
        parts,
        createdAt,
        completedAt,
        model,
        inputVisibility,
        inputSource,
        feedback,
      ];
}

/// One file changed by a message, aggregating all diffs that touch its path.
class ChangedFile {
  ChangedFile({required this.path, required this.diffs});

  final String path;
  final List<ToolDiff> diffs;

  int get added => diffs.fold(0, (sum, d) => sum + d.added);
  int get removed => diffs.fold(0, (sum, d) => sum + d.removed);

  /// Filename component of [path] for the primary label.
  String get fileName {
    final trimmed = path.replaceAll(RegExp(r'/+$'), '');
    final slash = trimmed.lastIndexOf('/');
    return slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
  }

  /// Directory prefix ("lib/relay/") for the dimmed secondary label.
  String get directory {
    final trimmed = path.replaceAll(RegExp(r'/+$'), '');
    final slash = trimmed.lastIndexOf('/');
    if (slash < 0) return '';
    return trimmed.substring(0, slash + 1);
  }
}

/// Parsed `snapshot.messages` list from a session snapshot event.
List<ChatMessage> parseSnapshotMessages(Object? snapshot) {
  final map = asStringKeyedMap(snapshot);
  if (map == null) return const [];
  final messages = map['messages'];
  if (messages is! List) return const [];
  final result = <ChatMessage>[];
  for (final m in messages) {
    final msgMap = asStringKeyedMap(m);
    if (msgMap != null) {
      final msg = ChatMessage.fromJson(msgMap);
      if (!msg.isEmpty) result.add(msg);
    }
  }
  return result;
}
