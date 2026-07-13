import 'dart:async';
import 'dart:math';

import 'ipc_codec.dart';
import 'models/remote_task.dart';
import 'relay_client.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

/// Creates a new desktop task/session over the RPC bridge and optionally
/// sends the first prompt (mirrors web remote `createTask` + `sendPrompt`).
class TaskFactory {
  TaskFactory(this._relay, {WorkspaceComposerSession? session})
      : _session = session;

  final RelayClient _relay;
  final WorkspaceComposerSession? _session;

  static final _rng = Random();

  /// Opens a workspace bridge, calls `zcode-task.createTask`, then
  /// `sendPrompt` when [prompt] is non-empty.
  Future<RemoteTask> createAndOptionallyPrompt({
    required String workspacePath,
    required String workspaceLabel,
    required String workspaceKind,
    String? workspaceIdentity,
    String? prompt,
    String provider = 'glm',
    String mode = 'yolo',
    String thoughtLevel = 'medium',
    String? model,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) async {
    final session = _session;
    if (session != null) {
      await session.ensureReady();
      return _createWithCall(
        call: session.call,
        workspacePath: workspacePath,
        workspaceLabel: workspaceLabel,
        workspaceKind: workspaceKind,
        workspaceIdentity: workspaceIdentity,
        prompt: prompt,
        provider: provider,
        mode: mode,
        thoughtLevel: thoughtLevel,
        model: model,
      );
    }

    final bridge = _relay.openBridge(workspacePath);
    try {
      await bridge.channelReady.timeout(initializeTimeout);
      return _createWithCall(
        call: bridge.call,
        workspacePath: workspacePath,
        workspaceLabel: workspaceLabel,
        workspaceKind: workspaceKind,
        workspaceIdentity: workspaceIdentity,
        prompt: prompt,
        provider: provider,
        mode: mode,
        thoughtLevel: thoughtLevel,
        model: model,
      );
    } on TimeoutException {
      throw StateError('Timed out waiting for workspace bridge Initialize');
    } finally {
      bridge.dispose();
      _relay.closeBridge(bridge);
    }
  }

  Future<RemoteTask> _createWithCall({
    required Future<Object?> Function(String channel, String method,
            [Object? arg])
        call,
    required String workspacePath,
    required String workspaceLabel,
    required String workspaceKind,
    String? workspaceIdentity,
    String? prompt,
    required String provider,
    required String mode,
    required String thoughtLevel,
    String? model,
  }) async {
    final created = await call(
      RpcChannels.task,
      'createTask',
      {
        'workspacePath': workspacePath,
        if (workspaceIdentity != null && workspaceIdentity.trim().isNotEmpty)
          'workspaceIdentity': workspaceIdentity.trim(),
        'provider': provider,
        'mode': mode,
        'thoughtLevel': thoughtLevel,
        if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
      },
    );

    final taskId = _extractTaskId(created);
    if (taskId == null || taskId.isEmpty) {
      throw StateError('createTask returned no taskId: $created');
    }

    final title = (prompt ?? '').trim();
    if (title.isNotEmpty) {
      final ids = newPromptIds();
      await sendFollowUpPrompt(
        call: call,
        taskId: taskId,
        workspacePath: workspacePath,
        workspaceIdentity: workspaceIdentity,
        provider: provider,
        content: title,
        mode: mode,
        thoughtLevel: thoughtLevel,
        model: model,
        messageIds: ids,
        clientMode: 'web-remote-replayable',
      );
    }

    final now = DateTime.now();
    return RemoteTask(
      taskId: taskId,
      title: title.isEmpty ? '' : title,
      status: title.isEmpty ? TaskStatus.unknown : TaskStatus.running,
      provider: provider,
      workspaceLabel: workspaceLabel,
      workspacePath: workspacePath,
      workspaceKind: workspaceKind,
      createdAt: now,
      updatedAt: now,
      archived: false,
    );
  }

  static String? _extractTaskId(Object? created) {
    if (created is! Map) return null;
    final map = Map<String, dynamic>.from(created);
    final direct = map['taskId'] ?? map['sessionId'] ?? map['id'];
    if (direct is String && direct.isNotEmpty) return direct;
    final session = map['session'];
    if (session is Map) {
      final nested = session['sessionId'] ?? session['taskId'] ?? session['id'];
      if (nested is String && nested.isNotEmpty) return nested;
    }
    final task = map['task'];
    if (task is Map) {
      final nested = task['taskId'] ?? task['sessionId'] ?? task['id'];
      if (nested is String && nested.isNotEmpty) return nested;
    }
    return null;
  }

  static ({String inputId, String queryId, String messageId}) newPromptIds() {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final noise = _rng.nextInt(0xffffff).toRadixString(16).padLeft(6, '0');
    final base = '${stamp}_$noise';
    return (
      inputId: 'in_$base',
      queryId: 'q_$base',
      messageId: 'msg_$base',
    );
  }

  /// Sends a follow-up message in an existing task (web: resumeTask + sendPrompt).
  ///
  /// [model], [mode], and [thoughtLevel] are only sent to the desktop when
  /// non-null — omit them to keep the desktop composer's current selection.
  static Future<void> sendFollowUpPrompt({
    required Future<Object?> Function(String channel, String method,
            [Object? arg])
        call,
    required String taskId,
    required String workspacePath,
    String? workspaceIdentity,
    String? provider,
    required String content,
    String? mode,
    String? thoughtLevel,
    String? model,
    ({String inputId, String queryId, String messageId})? messageIds,
    String clientMode = 'desktop-continuous',
  }) async {
    final text = content.trim();
    if (text.isEmpty) return;

    final modeValue = mode?.trim();
    if (modeValue != null && modeValue.isNotEmpty) {
      try {
        await call(
          RpcChannels.task,
          'setMode',
          {'taskId': taskId, 'mode': modeValue},
        );
      } catch (_) {
        // Non-fatal if the desktop already uses this mode.
      }
    }

    try {
      await call(
        RpcChannels.task,
        'resumeTask',
        {
          'taskId': taskId,
          'workspacePath': workspacePath,
          if (workspaceIdentity != null && workspaceIdentity.trim().isNotEmpty)
            'workspaceIdentity': workspaceIdentity.trim(),
          if (provider != null && provider.trim().isNotEmpty)
            'provider': provider.trim(),
          if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
          if (thoughtLevel != null && thoughtLevel.trim().isNotEmpty)
            'thoughtLevel': thoughtLevel.trim(),
        },
      );
    } catch (e) {
      if (!isSessionInactiveIpcError(e)) rethrow;
    }

    final ids = messageIds ?? newPromptIds();

    try {
      await call(
        RpcChannels.task,
        'sendPrompt',
        {
          'taskId': taskId,
          'traceId': ids.inputId,
          'queryId': ids.queryId,
          'messageId': ids.messageId,
          'content': text,
          'clientMode': clientMode,
        },
      );
      return;
    } catch (taskError) {
      // Fallback: some desktop builds route follow-ups via zcode-session.
      try {
        await call(
          RpcChannels.session,
          'sendPrompt',
          {
            'workspacePath': workspacePath,
            if (workspaceIdentity != null &&
                workspaceIdentity.trim().isNotEmpty)
              'workspaceIdentity': workspaceIdentity.trim(),
            'sessionId': taskId,
            'inputId': ids.inputId,
            'queryId': ids.queryId,
            'messageId': ids.messageId,
            'content': text,
          },
        );
      } catch (_) {
        throw taskError;
      }
    }
  }
}
