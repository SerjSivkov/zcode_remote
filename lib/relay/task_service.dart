import 'dart:async';

import 'git_service.dart';
import 'ipc_codec.dart';
import 'relay_client.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

/// File path metadata from `getTaskSessionFilePath` / `getTaskNativeSessionLogFile`.
class TaskFilePathResult {
  const TaskFilePathResult({
    this.path,
    this.exists = false,
    this.provider,
  });

  final String? path;
  final bool exists;
  final String? provider;

  static TaskFilePathResult parse(Object? raw) {
    if (raw is! Map) {
      return const TaskFilePathResult();
    }
    final map = Map<String, dynamic>.from(raw);
    if (map['result'] is Map) {
      return parse(map['result']);
    }
    if (map['data'] is Map) {
      return parse(map['data']);
    }
    final path = map['path']?.toString().trim();
    return TaskFilePathResult(
      path: path != null && path.isNotEmpty ? path : null,
      exists: map['exists'] == true,
      provider: map['provider']?.toString(),
    );
  }
}

/// Task lifecycle actions on the desktop `zcode-task` channel.
class TaskService {
  TaskService(
    this._relay, {
    WorkspaceComposerSession? session,
    RpcBridgeCall? call,
  })  : _session = session,
        _call = call {
    assert(
      session == null || call == null,
      'Provide either session or call, not both',
    );
  }

  final RelayClient _relay;
  final WorkspaceComposerSession? _session;
  final RpcBridgeCall? _call;

  Future<void> setTaskPinned({
    required String taskId,
    required String workspacePath,
    required bool pinned,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) => call(
        RpcChannels.task,
        'setTaskPinned',
        _taskScope(
          taskId: taskId,
          workspacePath: workspacePath,
          workspaceIdentity: workspaceIdentity,
          extra: {'pinned': pinned},
        ),
      ),
    );
  }

  Future<void> renameTask({
    required String taskId,
    required String workspacePath,
    required String title,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) => call(
        RpcChannels.task,
        'renameTask',
        _taskScope(
          taskId: taskId,
          workspacePath: workspacePath,
          workspaceIdentity: workspaceIdentity,
          extra: {'title': title},
        ),
      ),
    );
  }

  Future<void> archiveTask({
    required String taskId,
    required String workspacePath,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) => call(
        RpcChannels.task,
        'archiveTask',
        _taskScope(
          taskId: taskId,
          workspacePath: workspacePath,
          workspaceIdentity: workspaceIdentity,
        ),
      ),
    );
  }

  Future<void> setTaskUnread({
    required String taskId,
    required String workspacePath,
    required bool unread,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) => call(
        RpcChannels.task,
        'setTaskUnread',
        _taskScope(
          taskId: taskId,
          workspacePath: workspacePath,
          workspaceIdentity: workspaceIdentity,
          extra: {'unread': unread},
        ),
      ),
    );
  }

  Future<TaskFilePathResult> getTaskSessionFilePath({
    required String taskId,
    required String workspacePath,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) async {
        final raw = await call(
          RpcChannels.task,
          'getTaskSessionFilePath',
          _taskScope(
            taskId: taskId,
            workspacePath: workspacePath,
            workspaceIdentity: workspaceIdentity,
          ),
        );
        return TaskFilePathResult.parse(raw);
      },
    );
  }

  Future<TaskFilePathResult> getTaskNativeSessionLogFile({
    required String taskId,
    required String workspacePath,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) async {
        final raw = await call(
          RpcChannels.task,
          'getTaskNativeSessionLogFile',
          _taskScope(
            taskId: taskId,
            workspacePath: workspacePath,
            workspaceIdentity: workspaceIdentity,
          ),
        );
        return TaskFilePathResult.parse(raw);
      },
    );
  }

  /// Persists like/dislike on an assistant turn (`zcode-task.setAssistantMessageFeedback`).
  ///
  /// [feedback] is `like`, `dislike`, or `null` to clear. Returns updated
  /// `messages` from the desktop when present.
  Future<List<Map<String, dynamic>>?> setAssistantMessageFeedback({
    required String taskId,
    required String workspacePath,
    required int turnIndex,
    required String? feedback,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) async {
        final raw = await call(
          RpcChannels.task,
          'setAssistantMessageFeedback',
          _taskScope(
            taskId: taskId,
            workspacePath: workspacePath,
            workspaceIdentity: workspaceIdentity,
            extra: {
              'turnIndex': turnIndex,
              'feedback': feedback,
            },
          ),
        );
        return _extractMessagesList(raw);
      },
    );
  }

  static List<Map<String, dynamic>>? _extractMessagesList(Object? raw) {
    final map = asStringKeyedMap(raw);
    if (map == null) return null;
    final nested = map['messages'] ?? asStringKeyedMap(map['result'])?['messages'];
    if (nested is! List) return null;
    return [
      for (final item in nested)
        if (item is Map<String, dynamic>) item,
    ];
  }

  /// Opens a feedback ticket on the desktop (`feedback.create`).
  Future<String?> submitTaskFeedback({
    required String title,
    required String description,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) {
    final call = _call;
    if (call != null) {
      return _submitFeedbackViaCall(call, title, description);
    }
    final session = _session;
    if (session != null) {
      return _submitFeedbackOnSession(session, title, description);
    }
    return _withBridge('', initializeTimeout, (bridge) async {
      return _submitFeedbackViaCall(bridge.call, title, description);
    });
  }

  Future<String?> _submitFeedbackViaCall(
    RpcBridgeCall call,
    String title,
    String description,
  ) async {
    final raw = await call(
      RpcChannels.feedback,
      'create',
      {
        'title': title,
        'type': 'bug',
        'module': 'Agent task',
        'severity': 'P2',
        'includeLogs': true,
        'description': description,
      },
    );
    return _extractFeedbackTicketId(raw);
  }

  Future<String?> _submitFeedbackOnSession(
    WorkspaceComposerSession session,
    String title,
    String description,
  ) {
    return _submitFeedbackViaCall(session.call, title, description);
  }

  static String? _extractFeedbackTicketId(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    if (map['result'] is Map) {
      return _extractFeedbackTicketId(map['result']);
    }
    final id = map['id'] ?? map['ticketId'];
    return id?.toString();
  }

  static Map<String, dynamic> _taskScope({
    required String taskId,
    required String workspacePath,
    String? workspaceIdentity,
    Map<String, dynamic>? extra,
  }) {
    return {
      'taskId': taskId,
      'workspacePath': workspacePath,
      if (workspaceIdentity != null && workspaceIdentity.trim().isNotEmpty)
        'workspaceIdentity': workspaceIdentity.trim(),
      ...?extra,
    };
  }

  Future<T> _invoke<T>(
    String workspacePath,
    Duration initializeTimeout,
    Future<T> Function(RpcBridgeCall call) run,
  ) {
    final call = _call;
    if (call != null) return run(call);
    final session = _session;
    if (session != null) return run(session.call);
    return _withBridge(workspacePath, initializeTimeout, run);
  }

  Future<T> _withBridge<T>(
    String workspacePath,
    Duration initializeTimeout,
    Future<T> Function(RpcBridgeCall call) run,
  ) async {
    final bridge = _relay.openBridge(workspacePath);
    try {
      if (!bridge.isInitialized) {
        await bridge.onInitialize.first.timeout(initializeTimeout);
      }
      return await run(bridge.call);
    } on TimeoutException {
      throw StateError('Timed out waiting for workspace bridge Initialize');
    } finally {
      bridge.dispose();
      _relay.closeBridge(bridge);
    }
  }
}
