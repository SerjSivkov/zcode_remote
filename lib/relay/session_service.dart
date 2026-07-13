import 'dart:async';

import 'git_service.dart';
import 'ipc_codec.dart';
import 'models/remote_task.dart';
import 'relay_client.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

/// Session-level RPC (`zcode-session`), e.g. fork after a turn.
class SessionService {
  SessionService(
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

  /// Forks the session after an assistant turn (web: `forkSessionAfterTurn`).
  Future<RemoteTask> forkAfterTurn({
    required String sessionId,
    required String workspacePath,
    required int turnIndex,
    String? messageId,
    String? workspaceIdentity,
    required RemoteTask sourceTask,
    Duration initializeTimeout = const Duration(seconds: 30),
  }) {
    return _invoke(
      workspacePath,
      initializeTimeout,
      (call) async {
        final raw = await call(
          RpcChannels.session,
          'forkSession',
          {
            'workspacePath': workspacePath,
            if (workspaceIdentity != null &&
                workspaceIdentity.trim().isNotEmpty)
              'workspaceIdentity': workspaceIdentity.trim(),
            'sessionId': sessionId,
            'target': messageId != null && messageId.isNotEmpty
                ? {
                    'kind': 'message',
                    'messageId': messageId,
                  }
                : {
                    'kind': 'turn',
                    'turnIndex': turnIndex,
                  },
          },
        );
        final forked = parseForkedTask(raw, sourceTask: sourceTask);
        if (forked == null) {
          throw StateError('forkSession returned no task metadata');
        }
        return forked;
      },
    );
  }

  /// Parses `forkSession` / snapshot payload into a [RemoteTask].
  static RemoteTask? parseForkedTask(
    Object? raw, {
    required RemoteTask sourceTask,
  }) {
    final root = asStringKeyedMap(raw);
    if (root == null) return null;

    final snapshot = asStringKeyedMap(root['snapshot']) ?? root;
    final session = asStringKeyedMap(snapshot['session']);
    if (session == null) return null;

    final taskId = session['sessionId'] as String? ??
        session['taskId'] as String? ??
        '';
    if (taskId.isEmpty) return null;

    DateTime? ms(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;

    final workspace = asStringKeyedMap(session['workspace']);
    final title = (session['title'] as String? ?? '').trim();

    return RemoteTask(
      taskId: taskId,
      title: title.isEmpty ? sourceTask.title : title,
      status: TaskStatus.unknown,
      provider: sourceTask.provider,
      workspaceLabel: sourceTask.workspaceLabel,
      workspacePath:
          workspace?['workspacePath'] as String? ?? sourceTask.workspacePath,
      workspaceKind: sourceTask.workspaceKind,
      createdAt: ms(session['createdAt']) ?? DateTime.now(),
      updatedAt: ms(session['updatedAt']) ?? DateTime.now(),
      archived: false,
      pinned: false,
      unread: false,
    );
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
