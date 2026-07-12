import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'ipc_codec.dart';

/// Manages one workspace RPC bridge and the VS Code IPC channel over it.
///
/// Flow (verified live against the relay):
///  1. Send `{zcode_type: workspace-bridge-open, bridgeSessionId, workspaceKey}`.
///  2. Receive `workspace-bridge-ready`.
///  3. Desktop sends IPC `Initialize` as the first `rpc-frame`.
///  4. Issue channel calls / event listens as outgoing `rpc-frame`s.
///
/// Wire detail (important): over the relay bridge each `rpc-frame.dataBase64`
/// carries **one complete IPC message body** (serialized `header[]` + `data`),
/// NOT wrapped in the 13-byte socket-frame header that the desktop uses on
/// direct sockets. Verified: `BAEGyAEA` decodes directly to `[200]`
/// (Initialize); `BAIGyQEG…` to `[201,53]` + object (PromiseSuccess).
class RpcBridge {
  RpcBridge({
    required this.workspaceKey,
    required this.sendPayload,
    this.taskId,
  });

  final String workspaceKey;
  final String? taskId;

  /// Sends a relay `data` payload (the bridge's uplink).
  final void Function(Map<String, dynamic> payload) sendPayload;

  final String bridgeSessionId =
      'br_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';

  bool _initialized = false;
  int _seqOut = 0;
  int _requestId = 0;

  final _pending = <int, void Function(IpcMessage)>{};
  final _eventHandlers = <int, void Function(Object? data)>{};
  final _onInitializeController = StreamController<void>.broadcast();

  bool get isInitialized => _initialized;

  /// Fires once when the desktop sends IPC `Initialize` (channel is ready).
  Stream<void> get onInitialize => _onInitializeController.stream;

  void open() {
    sendPayload({
      'zcode_type': 'workspace-bridge-open',
      'requestId': 'wbo_${DateTime.now().millisecondsSinceEpoch}',
      'bridgeSessionId': bridgeSessionId,
      'bridgeGeneration': 1,
      'workspaceKey': workspaceKey,
      if (taskId != null) 'taskId': taskId,
    });
  }

  /// Feeds an incoming relay payload; returns true if it belonged to this
  /// bridge.
  bool acceptPayload(Map<String, dynamic> payload) {
    if (payload['zcode_type'] == 'rpc-frame' &&
        payload['bridgeSessionId'] == bridgeSessionId) {
      final data = payload['dataBase64'];
      if (data is String) {
        final body = Uint8List.fromList(base64.decode(data));
        final message = parseIpcBody(body);
        if (message != null) _onIpc(message);
      }
      return true;
    }
    return false;
  }

  void _onIpc(IpcMessage message) {
    switch (message.type) {
      case IpcResponse.initialize:
        _initialized = true;
        if (!_onInitializeController.isClosed) {
          _onInitializeController.add(null);
        }
      case IpcResponse.promiseSuccess:
      case IpcResponse.promiseError:
      case IpcResponse.promiseErrorObj:
        final id = message.id;
        if (id != null) _pending.remove(id)?.call(message);
      case IpcResponse.eventFire:
        final id = message.id;
        if (id != null) _eventHandlers[id]?.call(message.data);
    }
  }

  /// Sends one IPC message body as an `rpc-frame` (no socket-frame wrapper).
  void _sendBody(Uint8List ipcBody) {
    _seqOut += 1;
    sendPayload({
      'zcode_type': 'rpc-frame',
      'bridgeSessionId': bridgeSessionId,
      'seq': _seqOut,
      'dataBase64': base64.encode(ipcBody),
    });
  }

  /// Calls `channel.method(arg)` and resolves with the response data.
  Future<Object?> call(String channel, String method, [Object? arg]) {
    final id = _requestId++;
    final writer = IpcWriter()
      ..writeValue([IpcRequest.promise, id, channel, method])
      ..writeValue(arg);

    final completer = Completer<Object?>();
    _pending[id] = (msg) {
      if (msg.type == IpcResponse.promiseSuccess) {
        completer.complete(msg.data);
      } else {
        completer.completeError(Exception('IPC error: ${msg.data}'));
      }
    };
    _sendBody(writer.takeBytes());
    return completer.future;
  }

  /// Subscribes to `channel.event(arg)`; [onEvent] fires for each `EventFire`.
  /// Returns the listener id for [disposeListener].
  int listen(
    String channel,
    String event,
    void Function(Object? data) onEvent, [
    Object? arg,
  ]) {
    final id = _requestId++;
    _eventHandlers[id] = onEvent;
    final writer = IpcWriter()
      ..writeValue([IpcRequest.eventListen, id, channel, event])
      ..writeValue(arg);
    _sendBody(writer.takeBytes());
    return id;
  }

  void disposeListener(int id) {
    _eventHandlers.remove(id);
    final writer = IpcWriter()
      ..writeValue([IpcRequest.eventDispose, id])
      ..writeValue(null);
    _sendBody(writer.takeBytes());
  }

  void dispose() {
    _pending.clear();
    _eventHandlers.clear();
    _onInitializeController.close();
  }
}
