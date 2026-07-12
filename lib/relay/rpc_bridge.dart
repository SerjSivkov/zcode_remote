import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'ipc_codec.dart';

/// Reassembles VS Code IPC socket frames from a byte stream.
///
/// Frame = 13-byte header + body:
///   type   u8      (offset 0)
///   id     u32be   (offset 1)
///   ack    u32be   (offset 5)
///   length u32be   (offset 9)
/// followed by `length` bytes of body. Verified against the live desktop.
class IpcFrameStream {
  IpcFrameStream(this.onMessage);

  static const headerSize = 13;

  final void Function(IpcMessage message) onMessage;
  Uint8List _buffer = Uint8List(0);

  void addBytes(Uint8List bytes) {
    _buffer = Uint8List.fromList([..._buffer, ...bytes]);
    _drain();
  }

  void _drain() {
    while (_buffer.length >= headerSize) {
      final view = ByteData.sublistView(_buffer);
      final length = view.getUint32(9);
      final total = headerSize + length;
      if (_buffer.length < total) break;

      final body = Uint8List.sublistView(_buffer, headerSize, total);
      _buffer = Uint8List.sublistView(_buffer, total);

      if (length > 0) {
        final message = parseIpcBody(body);
        if (message != null) onMessage(message);
      }
    }
  }

  /// Builds an outgoing socket frame with a `Regular` type (0).
  static Uint8List buildFrame(Uint8List body) {
    final out = Uint8List(headerSize + body.length);
    final view = ByteData.sublistView(out);
    view.setUint8(0, 0); // Regular
    view.setUint32(1, 0); // id
    view.setUint32(5, 0); // ack
    view.setUint32(9, body.length);
    out.setRange(headerSize, out.length, body);
    return out;
  }
}

/// Manages one workspace RPC bridge and the IPC channel over it.
///
/// Flow (verified live):
///  1. Send `{zcode_type: workspace-bridge-open, bridgeSessionId, workspaceKey}`.
///  2. Receive `workspace-bridge-ready`.
///  3. Desktop sends IPC `Initialize` as the first `rpc-frame`.
///  4. Issue channel calls / event listens as outgoing `rpc-frame`s.
///
/// This class handles the transport; channel/method names are supplied by the
/// caller. It intentionally does not hardcode the (lazily-loaded) channel
/// vocabulary — those are passed in as they are confirmed.
class RpcBridge {
  RpcBridge({
    required this.workspaceKey,
    required this.sendPayload,
    this.taskId,
  }) {
    _frames = IpcFrameStream(_onIpc);
  }

  final String workspaceKey;
  final String? taskId;

  /// Sends a relay `data` payload (the bridge's uplink).
  final void Function(Map<String, dynamic> payload) sendPayload;

  late final IpcFrameStream _frames;
  final String bridgeSessionId =
      'br_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';

  bool _initialized = false;
  int _seqOut = 0;
  int _requestId = 0;

  final _pending = <int, void Function(IpcMessage)>{};
  final _eventHandlers = <int, void Function(Object? data)>{};

  bool get isInitialized => _initialized;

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

  /// Feeds an incoming relay payload; returns true if it belonged to this bridge.
  bool acceptPayload(Map<String, dynamic> payload) {
    final type = payload['zcode_type'];
    if (type == 'rpc-frame' && payload['bridgeSessionId'] == bridgeSessionId) {
      final data = payload['dataBase64'];
      if (data is String) {
        _frames.addBytes(Uint8List.fromList(base64.decode(data)));
      }
      return true;
    }
    return false;
  }

  void _onIpc(IpcMessage message) {
    switch (message.type) {
      case IpcResponse.initialize:
        _initialized = true;
      case IpcResponse.promiseSuccess:
      case IpcResponse.promiseError:
        final id = message.id;
        if (id != null) _pending.remove(id)?.call(message);
      case IpcResponse.eventFire:
        final id = message.id;
        if (id != null) _eventHandlers[id]?.call(message.data);
    }
  }

  void _sendFrame(Uint8List ipcBody) {
    _seqOut += 1;
    final socketFrame = IpcFrameStream.buildFrame(ipcBody);
    sendPayload({
      'zcode_type': 'rpc-frame',
      'bridgeSessionId': bridgeSessionId,
      'seq': _seqOut,
      'dataBase64': base64.encode(socketFrame),
    });
  }

  /// Calls `channel.method(arg)` and resolves with the response data.
  Future<Object?> call(String channel, String method, [Object? arg]) {
    final id = _requestId++;
    final writer = IpcWriter()
      ..writeValue([IpcRequest.promise, id, channel, method])
      ..writeValue(arg);

    final completer = _Completer();
    _pending[id] = (msg) {
      if (msg.type == IpcResponse.promiseSuccess) {
        completer.complete(msg.data);
      } else {
        completer.completeError(
          Exception('IPC error: ${msg.data}'),
        );
      }
    };
    _sendFrame(writer.takeBytes());
    return completer.future;
  }

  /// Subscribes to `channel.event(arg)`; [onEvent] fires for each `EventFire`.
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
    _sendFrame(writer.takeBytes());
    return id;
  }

  void disposeListener(int id) {
    _eventHandlers.remove(id);
    final writer = IpcWriter()
      ..writeValue([IpcRequest.eventDispose, id])
      ..writeValue(null);
    _sendFrame(writer.takeBytes());
  }
}

/// Minimal completer wrapper (avoids importing dart:async at call sites).
class _Completer {
  final _c = Completer<Object?>();
  Future<Object?> get future => _c.future;
  void complete(Object? v) => _c.complete(v);
  void completeError(Object e) => _c.completeError(e);
}
