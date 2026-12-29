import 'dart:convert';
import 'dart:math';

import 'ipc_codec.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';

/// Stable client id for this install (web `gme` / `zcode-v4-client-id:v1`).
String conversationClientId() => 'client-zcode-remote-mobile';

/// One option of a permission / user-input interaction (web `tqn`, `nqn`).
class InteractionOption {
  const InteractionOption({
    required this.optionId,
    required this.label,
    this.kind,
    this.response,
  });

  final String optionId;
  final String label;
  final String? kind;
  final Map<String, dynamic>? response;

  /// Normalised option kind (web `L3`).
  String get decisionKind {
    final k = (kind ?? '').toLowerCase();
    final allows = k.contains('allow') || k.contains('approve');
    final denies = k.contains('reject') || k.contains('deny');
    final always = k.contains('always');
    if (allows && always) return 'allowAlways';
    if (allows) return 'allowOnce';
    if (denies && always) return 'rejectAlways';
    if (denies) return 'rejectOnce';
    return 'custom';
  }

  /// Permission decision matching web `eqn` when `response` is absent.
  Map<String, Object?> defaultPermissionResponse(Map<String, dynamic> detail) {
    if (response != null) return Map<String, dynamic>.from(response!);
    switch (decisionKind) {
      case 'rejectOnce':
      case 'rejectAlways':
        return {'decision': 'deny'};
      case 'allowAlways':
        final scopeKey = const ['command', 'url', 'file_path', 'path', 'pattern']
            .cast<String>()
            .map((key) => detail[key])
            .whereType<String>()
            .firstWhere(
              (v) => v.trim().isNotEmpty,
              orElse: () => '',
            );
        return {
          'decision': 'allow',
          if (scopeKey.isNotEmpty)
            'permissionUpdates': [
              {
                'type': 'addRules',
                'behavior': 'allow',
                'rules': [
                  {
                    'toolName': detail['toolName'],
                    'ruleContent': scopeKey,
                  },
                ],
              },
            ],
        };
      default:
        return {'decision': 'allow'};
    }
  }

  factory InteractionOption.fromJson(Map<String, dynamic> json) {
    return InteractionOption(
      optionId: (json['optionId'] ?? json['id'] ?? '').toString(),
      label: (json['label'] ?? json['name'] ?? json['optionId'] ?? '')
          .toString(),
      kind: json['kind']?.toString(),
      response: asStringKeyedMap(json['response']),
    );
  }
}

/// A blocking interaction from the desktop agent (web `pendingInteractions`).
class PendingInteraction {
  const PendingInteraction({
    required this.interactionId,
    required this.kind,
    this.summary,
    this.prompt,
    this.toolName,
    this.toolCallId,
    this.freeText = false,
    this.sensitive = false,
    this.options = const [],
    this.questions,
  });

  final String interactionId;
  final String kind;
  final String? summary;
  final String? prompt;
  final String? toolName;
  final String? toolCallId;
  final bool freeText;
  final bool sensitive;
  final List<InteractionOption> options;
  final List<dynamic>? questions;

  /// True when this interaction needs a decision from the user.
  bool get isActionable =>
      kind == 'permission' ||
      kind == 'userInput' ||
      kind == 'elicitation' ||
      kind == 'pluginInstall';

  String get displayTitle {
    switch (kind) {
      case 'permission':
        return toolName ?? summary ?? 'Permission required';
      case 'userInput':
      case 'elicitation':
        return prompt ?? summary ?? 'Input required';
      default:
        return summary ?? prompt ?? kind;
    }
  }

  static PendingInteraction? fromJson(Object? raw) {
    final map = asStringKeyedMap(raw);
    if (map == null) return null;
    final id = map['interactionId']?.toString();
    if (id == null || id.isEmpty) return null;
    final payload = asStringKeyedMap(map['payload']) ?? map;
    final kind = (payload['kind'] ?? map['kind'] ?? '').toString();
    final options = (payload['options'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(InteractionOption.fromJson)
        .toList(growable: false);
    return PendingInteraction(
      interactionId: id,
      kind: kind,
      summary: payload['summary']?.toString(),
      prompt: payload['prompt']?.toString(),
      toolName: payload['toolName']?.toString(),
      toolCallId: payload['toolCallId']?.toString(),
      freeText: payload['freeText'] == true,
      sensitive: payload['sensitive'] == true,
      options: options,
      questions: payload['questions'] as List<dynamic>?,
    );
  }

  static List<PendingInteraction> fromList(Object? raw) {
    if (raw is! List<dynamic>) return const [];
    return raw
        .map(PendingInteraction.fromJson)
        .whereType<PendingInteraction>()
        .where((interaction) => interaction.isActionable)
        .toList(growable: false);
  }
}

/// Answer sent to `resolveInteraction` (web `np` command envelope).
class InteractionAnswer {
  const InteractionAnswer({
    this.optionId,
    this.freeText,
    this.action,
    this.content,
    this.decision,
    this.permissionUpdates,
  });

  final String? optionId;
  final String? freeText;
  final String? action;
  final Map<String, dynamic>? content;
  final String? decision;
  final List<dynamic>? permissionUpdates;

  Map<String, dynamic> toJson() => {
        if (optionId != null) 'optionId': optionId,
        if (freeText != null) 'freeText': freeText,
        if (action != null) 'action': action,
        if (content != null) 'content': content,
        if (decision != null) 'decision': decision,
        if (permissionUpdates != null) 'permissionUpdates': permissionUpdates,
      };

  /// Builds an answer from a selected permission option (web `onRespond`).
  factory InteractionAnswer.forOption(
    PendingInteraction interaction,
    InteractionOption option, {
    String? freeText,
  }) {
    if (interaction.kind == 'permission') {
      final response = option.defaultPermissionResponse({
        'toolName': interaction.toolName ?? '',
      });
      return InteractionAnswer(
        optionId: option.optionId,
        freeText: (freeText ?? '').trim().isEmpty ? null : freeText!.trim(),
        decision: response['decision']?.toString(),
        permissionUpdates: response['permissionUpdates'] as List<dynamic>?,
      );
    }
    return InteractionAnswer(
      optionId: option.optionId,
      freeText: (freeText ?? '').trim().isEmpty ? null : freeText!.trim(),
    );
  }

  factory InteractionAnswer.forElicitation(
    String action, {
    Map<String, dynamic>? content,
  }) =>
      InteractionAnswer(action: action, content: content);
}

/// Builds a V4 conversation command envelope (web `np`).
///
/// Used for `resolveInteraction`, `stop`, `snoozeInteractionAutoResolution`,
/// `pauseGoal`, `resumeGoal`, `editUserQuery`, `setFollowupMode`, etc.
class ConversationCommandEnvelope {
  ConversationCommandEnvelope({
    required this.sessionId,
    required this.type,
    required this.payload,
    String? commandId,
    String? clientId,
    int? issuedAt,
  })  : commandId = commandId ??
            'cmd_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}_'
            '${Random().nextInt(1 << 32).toRadixString(16)}',
        clientId = clientId ?? conversationClientId(),
        issuedAt = issuedAt ?? DateTime.now().millisecondsSinceEpoch;

  final String sessionId;
  final String type;
  final Map<String, dynamic> payload;
  final String commandId;
  final String clientId;
  final int issuedAt;

  Map<String, dynamic> toJson() => {
        'commandId': commandId,
        'clientId': clientId,
        'sessionId': sessionId,
        'type': type,
        'payload': payload,
        'issuedAt': issuedAt,
      };
}

/// Sends V4 conversation commands over an existing [RpcBridge].
///
/// Web v4 routes these through `zcode-agent.sendConversationCommandV4` with
/// `{workspacePath, workspaceIdentity?, envelope}`. Older desktop builds do
/// not expose that method, so callers may provide a [legacyFallback] for
/// individual commands.
class ConversationCommandService {
  ConversationCommandService({
    required this.bridge,
    required this.workspacePath,
    this.workspaceIdentity,
    this.sessionId,
    this.legacyFallback,
  });

  final RpcBridge bridge;
  final String workspacePath;
  final String? workspaceIdentity;
  final String? sessionId;
  final Future<Object?> Function(String type, Map<String, dynamic> payload)?
      legacyFallback;

  Future<Object?> send(ConversationCommandEnvelope envelope) async {
    final arg = <String, dynamic>{
      'workspacePath': workspacePath,
      if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
        'workspaceIdentity': workspaceIdentity!.trim(),
      'envelope': envelope.toJson(),
    };
    try {
      return await bridge.call(
        RpcChannels.agent,
        'sendConversationCommandV4',
        arg,
      );
    } catch (e) {
      if (legacyFallback != null) {
        return legacyFallback!(envelope.type, envelope.payload);
      }
      rethrow;
    }
  }

  Future<Object?> resolveInteraction(
    String interactionId,
    InteractionAnswer answer, {
    String? targetSessionId,
  }) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for resolveInteraction'));
    }
    return send(ConversationCommandEnvelope(
      sessionId: sid,
      type: 'resolveInteraction',
      payload: {
        'interactionId': interactionId,
        'answer': answer.toJson(),
      },
    ));
  }

  Future<Object?> snoozeInteractionAutoResolution(
    String interactionId, {
    String? targetSessionId,
  }) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for snooze'));
    }
    return send(ConversationCommandEnvelope(
      sessionId: sid,
      type: 'snoozeInteractionAutoResolution',
      payload: {'interactionId': interactionId},
    ));
  }

  /// Sends a queued message immediately (web `sendText` with `delivery`).
  Future<Object?> sendTextWithDelivery(
    String text, {
    String delivery = 'startNow',
    String? targetSessionId,
  }) =>
      sendText(
        text,
        extra: {'delivery': delivery},
        targetSessionId: targetSessionId,
      );

  /// Edits a queued item (web `editQueueItem`).
  Future<Object?> editQueueItem({
    required String queueItemId,
    required String newText,
    int? baseRevision,
    String? targetSessionId,
  }) {
    final envelope = ConversationCommandEnvelope(
      sessionId: targetSessionId ?? sessionId ?? '',
      type: 'editQueueItem',
      payload: {'queueItemId': queueItemId, 'newText': newText},
    );
    if (baseRevision != null) {
      final json = envelope.toJson();
      json['baseRevision'] = baseRevision;
      return sendEnvelopeJson(json);
    }
    return send(envelope);
  }

  /// Removes a queued item (web `removeQueueItem`).
  Future<Object?> removeQueueItem(
    String queueItemId, {
    String? targetSessionId,
  }) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'removeQueueItem',
        payload: {'queueItemId': queueItemId},
      ));

  /// Runs a queued item now (web `runQueueItem` / `sendText` startNow).
  Future<Object?> runQueueItem(
    String queueItemId, {
    String? targetSessionId,
  }) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'runQueueItem',
        payload: {'queueItemId': queueItemId},
      ));

  /// Acknowledges a queue-confirmation dialog (web `clearQueueAndSend` /
  /// `keepQueueAndSend` sent as `sendText` with `queueAction`).
  Future<Object?> sendTextWithQueueAction(
    String text, {
    required String queueAction,
    List<String>? queueItemIds,
    String? targetSessionId,
  }) =>
      sendText(
        text,
        extra: {
          'queueAction': queueAction,
          'queueItemIds': ?queueItemIds,
        },
        targetSessionId: targetSessionId,
      );

  /// Pauses the active goal (web `pauseGoal`).
  Future<Object?> pauseGoal({String? targetSessionId}) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'pauseGoal',
        payload: {},
      ));

  /// Resumes a paused goal (web `resumeGoal`).
  Future<Object?> resumeGoal({String? targetSessionId}) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'resumeGoal',
        payload: {},
      ));

  /// Cancels a background work item (web `cancelBackgroundWork`).
  Future<Object?> cancelBackgroundWork(
    String workId, {
    String? targetSessionId,
  }) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'cancelBackgroundWork',
        payload: {'workId': workId},
      ));

  /// Resumes a saved workflow run (web `resumeWorkflowRun`).
  Future<Object?> resumeWorkflowRun(
    String workId, {
    String? targetSessionId,
  }) =>
      send(ConversationCommandEnvelope(
        sessionId: targetSessionId ?? sessionId ?? '',
        type: 'resumeWorkflowRun',
        payload: {'workId': workId},
      ));

  /// Sets the follow-up delivery mode (`queue` / `guide`), web
  /// `setFollowupMode`.
  Future<Object?> setFollowupMode(String mode, {String? targetSessionId}) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for setFollowupMode'));
    }
    return send(ConversationCommandEnvelope(
      sessionId: sid,
      type: 'setFollowupMode',
      payload: {'mode': mode},
    ));
  }

  /// Sends a text message via the V4 command envelope (web `sendText`).
  Future<Object?> sendText(
    String text, {
    Map<String, dynamic>? extra,
    String? targetSessionId,
  }) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for sendText'));
    }
    return send(ConversationCommandEnvelope(
      sessionId: sid,
      type: 'sendText',
      payload: {'text': text, ...?extra},
    ));
  }

  /// Edits and re-sends a previously submitted user query (web
  /// `editUserQuery`).
  ///
  /// [target] is the row target `{rowId, ...}`; [replacementKind] is usually
  /// `sendText` or `resumeGoal`; [baseRevision] / [baseLogEpoch] are optional
  /// CAS fields returned by the desktop snapshot.
  Future<Object?> editUserQuery({
    required Map<String, dynamic> target,
    required String newText,
    String replacementKind = 'sendText',
    int? baseRevision,
    String? baseLogEpoch,
    Map<String, dynamic>? modelSelection,
    String? mode,
    bool? planEnabled,
    int? contextAttachmentCount,
    String? targetSessionId,
  }) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for editUserQuery'));
    }
    final envelope = ConversationCommandEnvelope(
      sessionId: sid,
      type: 'editUserQuery',
      payload: {
        'target': target,
        'newText': newText,
        'replacementKind': replacementKind,
        'contextAttachmentCount': ?contextAttachmentCount,
        if (modelSelection != null || mode != null || planEnabled != null)
          'config': {
            'modelSelection': ?modelSelection,
            'mode': ?mode,
            'planEnabled': ?planEnabled,
          },
      },
    );
    if (baseRevision != null || baseLogEpoch != null) {
      final json = envelope.toJson();
      if (baseRevision != null) json['baseRevision'] = baseRevision;
      if (baseLogEpoch != null) json['baseLogEpoch'] = baseLogEpoch;
      return sendEnvelopeJson(json);
    }
    return send(envelope);
  }

  /// Sends a pre-built envelope JSON map (for CAS commands with extra fields).
  Future<Object?> sendEnvelopeJson(Map<String, dynamic> envelope) {
    final arg = <String, dynamic>{
      'workspacePath': workspacePath,
      if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
        'workspaceIdentity': workspaceIdentity!.trim(),
      'envelope': envelope,
    };
    return bridge.call(RpcChannels.agent, 'sendConversationCommandV4', arg);
  }

  /// Pauses the active generation (web `Mi('stop', ...)`).
  ///
  /// `expectedForegroundExecutionId` is optional; when known, the desktop
  /// rejects a stale stop request rather than stopping a newer turn.
  Future<Object?> stopGeneration({
    String? expectedForegroundExecutionId,
    String? targetSessionId,
  }) {
    final sid = targetSessionId ?? sessionId;
    if (sid == null || sid.isEmpty) {
      return Future.error(StateError('Missing sessionId for stop'));
    }
    return send(ConversationCommandEnvelope(
      sessionId: sid,
      type: 'stop',
      payload: {
        if (expectedForegroundExecutionId != null &&
            expectedForegroundExecutionId.isNotEmpty)
          'expectedForegroundExecutionId': expectedForegroundExecutionId,
      },
    ));
  }

  /// Answer status from a command result (`accepted` / `duplicate` / `noop`).
  static bool isAccepted(Object? result) {
    final map = asStringKeyedMap(result);
    final status = (map?['status'] ?? result)?.toString();
    return status == 'accepted' || status == 'duplicate' || status == 'noop';
  }

  /// Decodes a raw JSON command envelope in tests / diagnostics.
  static ConversationCommandEnvelope? decodeEnvelope(Object? raw) {
    final map = raw is String
        ? (jsonDecode(raw) as Map<String, dynamic>? ?? const {})
        : asStringKeyedMap(raw);
    if (map == null) return null;
    final session = map['sessionId']?.toString();
    final type = map['type']?.toString();
    final payload = asStringKeyedMap(map['payload']);
    if (session == null || type == null || payload == null) return null;
    return ConversationCommandEnvelope(
      sessionId: session,
      type: type,
      payload: payload,
      commandId: map['commandId']?.toString(),
      clientId: map['clientId']?.toString(),
      issuedAt: map['issuedAt'] is int ? map['issuedAt'] as int : null,
    );
  }
}

/// Encodes a command envelope as JSON for logging/tests.
String encodeCommandEnvelope(ConversationCommandEnvelope envelope) =>
    jsonEncode(envelope.toJson());
