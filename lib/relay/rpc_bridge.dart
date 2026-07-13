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
    required this.openBridgeGeneration,
    this.taskId,
  });

  final String workspaceKey;
  final String? taskId;

  /// Sends a relay `data` payload (the bridge's uplink).
  final void Function(Map<String, dynamic> payload) sendPayload;

  final String bridgeSessionId =
      'br_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';

  /// Generation sent on `workspace-bridge-open` (incremented per open).
  final int openBridgeGeneration;

  int? _bridgeGeneration;
  String? _recoveryId;
  String? _initialTaskId;
  bool _ready = false;
  bool _initialized = false;
  int _seqOut = 0;
  int _requestId = 0;

  /// Highest inbound `seq` delivered so far. The desktop numbers frames
  /// monotonically from 1 (verified: first frame is seq 1).
  int _lastInSeq = 0;

  final _pending = <int, void Function(IpcMessage)>{};
  final _eventHandlers = <int, void Function(Object? data)>{};
  final _outboundQueue = <void Function()>[];
  final _onReadyController = StreamController<void>.broadcast();
  final _onInitializeController = StreamController<void>.broadcast();
  final _onGapController = StreamController<FrameGap>.broadcast();
  final _onBridgeErrorController = StreamController<String>.broadcast();
  Completer<void>? _channelReadyCompleter;

  bool get isReady => _ready;

  bool get isInitialized => _initialized;

  /// True once both `workspace-bridge-ready` and IPC `Initialize` arrived.
  bool get isChannelReady => _ready && _initialized;

  /// Fires once when the relay acknowledges `workspace-bridge-ready`.
  Stream<void> get onReady => _onReadyController.stream;

  /// Fires once when the desktop sends IPC `Initialize` (channel is ready).
  Stream<void> get onInitialize => _onInitializeController.stream;

  /// Fires when the relay rejects the bridge open (`workspace-bridge-error`).
  Stream<String> get onBridgeError => _onBridgeErrorController.stream;

  /// Completes when [isChannelReady] becomes true.
  Future<void> get channelReady {
    if (isChannelReady) return Future.value();
    _channelReadyCompleter ??= Completer<void>();
    return _channelReadyCompleter!.future;
  }

  /// Task id echoed by the relay in `workspace-bridge-ready`, if any.
  String? get initialTaskId => _initialTaskId;

  /// Task id to sync with the desktop view state (`initialTaskId` or open arg).
  String? get effectiveTaskId => _initialTaskId ?? taskId;

  /// Fires when an inbound frame arrives out of order (a gap), meaning one or
  /// more whole IPC messages were missed. The consumer should recover by
  /// pulling an authoritative snapshot (`includeSnapshot: true`).
  Stream<FrameGap> get onGap => _onGapController.stream;

  /// Re-baseline the inbound sequence after a recovery snapshot, so post-gap
  /// frames are accepted from the snapshot's position instead of being treated
  /// as duplicates or further gaps.
  void resyncFrom(int seq) => _lastInSeq = seq;

  void open() {
    sendPayload({
      'zcode_type': 'workspace-bridge-open',
      'requestId': 'wbo_${DateTime.now().millisecondsSinceEpoch}',
      'bridgeSessionId': bridgeSessionId,
      'bridgeGeneration': openBridgeGeneration,
      'workspaceKey': workspaceKey,
      if (taskId != null) 'taskId': taskId,
    });
  }

  /// Handles `workspace-bridge-ready` from the relay (web parity).
  void acceptBridgeReady(Map<String, dynamic> payload) {
    if (payload['bridgeSessionId'] != bridgeSessionId) return;

    final bridge = payload['bridge'];
    if (bridge is Map<String, dynamic>) {
      _bridgeGeneration = bridge['bridgeGeneration'] as int? ??
          payload['bridgeGeneration'] as int? ??
          openBridgeGeneration;
      final recovery = bridge['recoveryId'] ?? payload['recoveryId'];
      if (recovery != null) _recoveryId = recovery.toString();
      final initialTask = bridge['initialTaskId'] ?? payload['initialTaskId'];
      if (initialTask is String && initialTask.isNotEmpty) {
        _initialTaskId = initialTask;
      }
    } else {
      _bridgeGeneration =
          payload['bridgeGeneration'] as int? ?? openBridgeGeneration;
      final recovery = payload['recoveryId'];
      if (recovery != null) _recoveryId = recovery.toString();
    }

    _ready = true;
    if (!_onReadyController.isClosed) _onReadyController.add(null);
    _maybeFlushOutbound();
    _completeChannelReadyIfNeeded();
  }

  /// Handles `workspace-bridge-error` from the relay.
  void acceptBridgeError(Map<String, dynamic> payload) {
    if (payload['bridgeSessionId'] != bridgeSessionId) return;
    final reason = payload['reason'] ?? payload['error'] ?? 'bridge error';
    if (!_onBridgeErrorController.isClosed) {
      _onBridgeErrorController.add(reason.toString());
    }
    _failChannelReady(StateError(reason.toString()));
  }

  /// Feeds an incoming relay payload; returns true if it belonged to this
  /// bridge.
  ///
  /// Sequence reassembly (adapted from the web client's `acceptPayload`):
  ///  * `seq <= lastSeq` → duplicate/replay, drop silently.
  ///  * `seq == lastSeq + 1` → in order, deliver and advance.
  ///  * `seq  > lastSeq + 1` → gap: fire [onGap] so the consumer pulls a
  ///    snapshot to backfill the missed messages. We still deliver this frame
  ///    (it is a complete IPC message) and resync the position to it, avoiding
  ///    a "gap storm" on every subsequent in-order frame.
  bool acceptPayload(Map<String, dynamic> payload) {
    if (payload['zcode_type'] != 'rpc-frame' ||
        payload['bridgeSessionId'] != bridgeSessionId) {
      return false;
    }

    final seq = payload['seq'];
    if (seq is int) {
      if (seq <= _lastInSeq) {
        // Duplicate or replayed frame — already delivered.
        return true;
      }
      final expected = _lastInSeq + 1;
      if (seq != expected) {
        _onGapController.add(FrameGap(expected: expected, received: seq));
      }
      _lastInSeq = seq;
    }

    final data = payload['dataBase64'];
    if (data is String) {
      final body = Uint8List.fromList(base64.decode(data));
      final message = parseIpcBody(body);
      if (message != null) _onIpc(message);
    }
    return true;
  }

  void _onIpc(IpcMessage message) {
    switch (message.type) {
      case IpcResponse.initialize:
        _initialized = true;
        _maybeFlushOutbound();
        _completeChannelReadyIfNeeded();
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

  /// Queues outbound IPC until relay ready + desktop Initialize (web parity).
  void _sendWhenReady(void Function() send) {
    if (isChannelReady) {
      send();
    } else {
      _outboundQueue.add(send);
    }
  }

  void _maybeFlushOutbound() {
    if (!isChannelReady || _outboundQueue.isEmpty) return;
    final queue = List<void Function()>.from(_outboundQueue);
    _outboundQueue.clear();
    for (final send in queue) {
      send();
    }
  }

  void _completeChannelReadyIfNeeded() {
    if (!isChannelReady) return;
    final completer = _channelReadyCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _failChannelReady(Object error) {
    final completer = _channelReadyCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(error);
    }
  }

  /// Sends one IPC message body as an `rpc-frame` (no socket-frame wrapper).
  void _sendBody(Uint8List ipcBody) {
    _seqOut += 1;
    sendPayload({
      'zcode_type': 'rpc-frame',
      'bridgeSessionId': bridgeSessionId,
      if (_bridgeGeneration != null) 'bridgeGeneration': _bridgeGeneration,
      if (_recoveryId != null) 'recoveryId': _recoveryId,
      'seq': _seqOut,
      'dataBase64': base64.encode(ipcBody),
    });
  }

  /// Calls `channel.method(arg)` and resolves with the response data.
  Future<Object?> call(String channel, String method, [Object? arg]) {
    final id = _requestId++;
    final writer = IpcWriter()
      ..writeValue([IpcRequest.promise, id, channel, method])
      ..writeValue(ipcEncodeCallArgs(arg));

    final completer = Completer<Object?>();
    _pending[id] = (msg) {
      if (msg.type == IpcResponse.promiseSuccess) {
        completer.complete(msg.data);
      } else {
        completer.completeError(Exception(formatIpcError(msg.data)));
      }
    };
    _sendWhenReady(() => _sendBody(writer.takeBytes()));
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
      ..writeValue(ipcEncodeListenArg(arg));
    _sendWhenReady(() => _sendBody(writer.takeBytes()));
    return id;
  }

  void disposeListener(int id) {
    _eventHandlers.remove(id);
    final writer = IpcWriter()
      ..writeValue([IpcRequest.eventDispose, id])
      ..writeValue(null);
    _sendWhenReady(() => _sendBody(writer.takeBytes()));
  }

  void dispose() {
    _outboundQueue.clear();
    _pending.clear();
    _eventHandlers.clear();
    _onReadyController.close();
    _onInitializeController.close();
    _onGapController.close();
    _onBridgeErrorController.close();
    _failChannelReady(StateError('RpcBridge disposed'));
  }
}

/// A detected gap in the inbound frame sequence.
class FrameGap {
  const FrameGap({required this.expected, required this.received});

  /// The seq we expected next (`lastSeq + 1`).
  final int expected;

  /// The seq that actually arrived (`> expected`).
  final int received;

  /// Number of missed frames.
  int get missed => received - expected;

  @override
  String toString() => 'FrameGap(expected $expected, got $received, '
      'missed $missed)';
}
