import 'dart:async';

import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';

/// Keeps one workspace RPC bridge open for the new-chat composer.
///
/// Mirrors the web remote `startDraft` flow: open `workspace-bridge-open`,
/// wait for IPC `Initialize`, then warm the workspace with a deferred draft
/// session so git/model/task channels behave like the browser composer.
class WorkspaceComposerSession {
  WorkspaceComposerSession({
    required RelayClient relay,
    required String workspacePath,
    String? workspaceIdentity,
    Duration initializeTimeout = const Duration(seconds: 25),
  })  : _relay = relay,
        workspacePath = workspacePath,
        workspaceIdentity = workspaceIdentity?.trim(),
        _initializeTimeout = initializeTimeout;

  final RelayClient _relay;
  final String workspacePath;
  final String? workspaceIdentity;
  final Duration _initializeTimeout;

  RpcBridge? _bridge;
  Future<void>? _ready;
  bool _disposed = false;

  bool get isReady => _bridge?.isInitialized ?? false;

  Future<void> ensureReady() {
    if (_disposed) {
      return Future.error(StateError('Workspace composer session disposed'));
    }
    _ready ??= _open();
    return _ready!;
  }

  Future<Object?> call(String channel, String method, [Object? arg]) async {
    await ensureReady();
    final bridge = _bridge;
    if (bridge == null) {
      throw StateError('Workspace bridge is not available');
    }
    return bridge.call(channel, method, arg);
  }

  Future<void> _open() async {
    final bridge = _relay.openBridge(workspacePath);
    _bridge = bridge;
    try {
      if (!bridge.isInitialized) {
        await bridge.onInitialize.first.timeout(_initializeTimeout);
      }
      await _warmDraftSession(bridge);
    } on TimeoutException {
      _tearDownBridge();
      throw StateError('Timed out waiting for workspace bridge Initialize');
    } catch (e) {
      _tearDownBridge();
      rethrow;
    }
  }

  Future<void> _warmDraftSession(RpcBridge bridge) async {
    try {
      await bridge.call(
        RpcChannels.session,
        'createSession',
        {
          'workspacePath': workspacePath,
          if (workspaceIdentity != null && workspaceIdentity!.isNotEmpty)
            'workspaceIdentity': workspaceIdentity,
          'persistence': 'deferred',
        },
      );
    } catch (_) {
      // Non-fatal: git/model may still work on an initialized bridge.
    }
  }

  void _tearDownBridge() {
    final bridge = _bridge;
    _bridge = null;
    if (bridge == null) return;
    bridge.dispose();
    _relay.closeBridge(bridge);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _ready = null;
    _tearDownBridge();
  }
}
