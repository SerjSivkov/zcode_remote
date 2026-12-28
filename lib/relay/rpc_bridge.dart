import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'ipc_codec.dart';
import 'rpc_frame_session.dart';
import 'rpc_frame_transport.dart';

/// Manages one workspace RPC bridge and the VS Code IPC channel over it.
///
/// Flow (web v4.2.1 parity):
///  1. Send `{zcode_type: workspace-bridge-open, terminalClientSessionId,
///     requestId, bridgeSessionId, bridgeGeneration, recoveryId?, workspaceKey,
///     taskId?, taskHostId?, project?}`.
///  2. Receive `workspace-bridge-ready` matching [openRequestId] (carries the
///     bridge identity: `bridgeGeneration` / `recoveryId`).
///  3. Desktop sends IPC `Initialize` as the first logical message.
///  4. Issue channel calls / event listens as outgoing logical messages.
///
/// Wire transport (web v4 parity, `rpc_frame_transport.dart` /
/// `rpc_frame_session.dart`): every logical IPC body is encoded into one or
/// more `rpc-frame` physical frames (global physical `seq`, logical
/// `messageSeq`, CRC-32 checksum, fragment range). Inbound frames are
/// reassembled in order and each completed message is acknowledged with
/// `rpc-frame-ack`; replays are re-acknowledged and dropped. Outbound frames
/// stay in a replay buffer until acknowledged and are replayed on reconnect.
/// Terminal protocol faults degrade the bridge and surface on [onBridgeError].
class RpcBridge {
  RpcBridge({
    required this.workspaceKey,
    required this.sendPayload,
    required this.openBridgeGeneration,
    this.taskId,
    this.terminalClientSessionId,
    this.recoveryId,
    this.taskHostId,
    this.project,
    this.openRequestId,
  });

  final String workspaceKey;
  final String? taskId;
  final String? terminalClientSessionId;
  final String? recoveryId;
  final String? taskHostId;
  final Map<String, Object?>? project;
  final String? openRequestId;

  /// Sends a relay `data` payload (the bridge's uplink).
  final void Function(Map<String, dynamic> payload) sendPayload;

  final String bridgeSessionId =
      'br_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';

  /// Generation sent on `workspace-bridge-open` (incremented per open).
  final int openBridgeGeneration;

  BridgeIdentity? _identity;
  RpcFrameAssembler? _assembler;
  RpcFrameSession? _session;
  bool _degraded = false;
  String? _degradeReason;
  bool _ready = false;
  bool _initialized = false;
  int _requestId = 0;

  final _pending = <int, void Function(IpcMessage)>{};
  final _eventHandlers = <int, void Function(Object? data)>{};
  final _outboundQueue = <void Function()>[];
  final _onReadyController = StreamController<void>.broadcast();
  final _onInitializeController = StreamController<void>.broadcast();
  final _onBridgeErrorController = StreamController<String>.broadcast();
  Completer<void>? _channelReadyCompleter;

  bool get isReady => _ready;

  bool get isInitialized => _initialized;

  /// True once both `workspace-bridge-ready` and IPC `Initialize` arrived
  /// and the transport has not degraded.
  bool get isChannelReady => _ready && _initialized && !_degraded;

  /// True once the transport has been degraded by a terminal fault.
  bool get isDegraded => _degraded;

  /// Bridge identity echoed by the relay (null until ready).
  BridgeIdentity? get identity => _identity;

  /// Highest outbound `messageSeq` acknowledged by the relay.
  int get lastAckedMessageSeq => _session?.lastAckedMessageSeq ?? 0;

  /// Fires once when the relay acknowledges `workspace-bridge-ready`.
  Stream<void> get onReady => _onReadyController.stream;

  /// Fires once when the desktop sends IPC `Initialize` (channel is ready).
  Stream<void> get onInitialize => _onInitializeController.stream;

  /// Fires when the relay rejects the bridge open (`workspace-bridge-error`)
  /// or the frame transport degrades.
  Stream<String> get onBridgeError => _onBridgeErrorController.stream;

  /// Completes when [isChannelReady] becomes true.
  Future<void> get channelReady {
    if (isChannelReady) return Future.value();
    _channelReadyCompleter ??= Completer<void>();
    return _channelReadyCompleter!.future;
  }

  /// Task id echoed by the relay in `workspace-bridge-ready`, if any.
  String? get initialTaskId => _initialTaskId;

  String? _initialTaskId;

  /// Task id to sync with the desktop view state (`initialTaskId` or open arg).
  String? get effectiveTaskId => _initialTaskId ?? taskId;

  /// Sends the raw `workspace-bridge-open` payload. Prefer
  /// `RelayClient.openBridge`, which correlates the response by `requestId`.
  void open() {
    sendPayload({
      'zcode_type': 'workspace-bridge-open',
      'terminalClientSessionId': terminalClientSessionId,
      'requestId': openRequestId,
      'bridgeSessionId': bridgeSessionId,
      'bridgeGeneration': openBridgeGeneration,
      if (recoveryId != null && recoveryId!.isNotEmpty) 'recoveryId': recoveryId,
      'workspaceKey': workspaceKey,
      if (taskId != null) 'taskId': taskId,
      if (taskHostId != null) 'taskHostId': taskHostId,
      if (project != null) 'project': project,
    });
  }

  /// Handles `workspace-bridge-ready` from the relay (web parity).
  void acceptBridgeReady(Map<String, dynamic> payload) {
    if (payload['bridgeSessionId'] != bridgeSessionId) return;
    // Correlate to the specific open request when the relay echoes requestId.
    final echoedRequestId = payload['requestId'];
    if (openRequestId != null &&
        echoedRequestId != null &&
        echoedRequestId != openRequestId) {
      return;
    }

    final bridge = payload['bridge'];
    int? generation;
    String? recoveryId;
    String? readySessionId;
    if (bridge is Map<String, dynamic>) {
      generation = _asInt(bridge['bridgeGeneration']) ??
          _asInt(payload['bridgeGeneration']);
      recoveryId = (bridge['recoveryId'] ?? payload['recoveryId'])?.toString()
          ?? recoveryId;
      final rawSid = bridge['bridgeSessionId'];
      if (rawSid is String && rawSid.isNotEmpty) readySessionId = rawSid;
      final initialTask = bridge['initialTaskId'] ?? payload['initialTaskId'];
      if (initialTask is String && initialTask.isNotEmpty) {
        _initialTaskId = initialTask;
      }
    } else {
      generation = _asInt(payload['bridgeGeneration']);
      final recovery = payload['recoveryId'];
      if (recovery != null) {
        recoveryId = recovery.toString();
      }
    }

    _identity = BridgeIdentity(
      bridgeSessionId: readySessionId ??
          ((payload['bridgeSessionId'] is String)
              ? payload['bridgeSessionId'] as String
              : bridgeSessionId),
      bridgeGeneration: generation,
      recoveryId: recoveryId,
    );
    _assembler = RpcFrameAssembler(identity: _identity!);
    _session = RpcFrameSession(
      identity: _identity!,
      sendFrame: (frame) {
        if (_degraded) return false;
        sendPayload(frame);
        return true;
      },
      onDegraded: (fault) => _degrade(fault.reasonCode),
    );

    _ready = true;
    if (!_onReadyController.isClosed) _onReadyController.add(null);
    _maybeFlushOutbound();
    _completeChannelReadyIfNeeded();
  }

  static int? _asInt(Object? value) =>
      value is int ? value : (value is num ? value.toInt() : null);

  /// Handles `workspace-bridge-error` from the relay.
  void acceptBridgeError(Map<String, dynamic> payload) {
    if (payload['bridgeSessionId'] != bridgeSessionId) return;
    final reason = payload['reason'] ?? payload['error'] ?? 'bridge error';
    _degrade(reason.toString());
  }

  /// Handles `bridge-degraded` from the relay (web parity).
  void acceptBridgeDegraded(Map<String, dynamic> payload) {
    if (payload['bridgeSessionId'] != bridgeSessionId) return;
    final reason =
        payload['reason'] ?? payload['reasonCode'] ?? 'bridge degraded';
    _degrade(reason.toString());
  }

  /// Feeds an incoming relay payload; returns true if it belonged to this
  /// bridge.
  ///
  /// Frame handling (web `acceptPayload`): identity must match exactly,
  /// physical frames are reassembled by [RpcFrameAssembler], each completed
  /// logical message is acknowledged with `rpc-frame-ack`, replays are
  /// re-acknowledged, terminal faults degrade the bridge. Legacy bare
  /// `{seq, dataBase64}` frames (older relays) are still accepted.
  bool acceptPayload(Map<String, dynamic> payload) {
    final ztype = payload['zcode_type'];
    if (ztype != 'rpc-frame' && ztype != 'rpc-frame-ack') return false;
    if (payload['bridgeSessionId'] != bridgeSessionId) return false;

    if (ztype == 'rpc-frame-ack') {
      final identity = _identity;
      if (identity == null || identity.isForeignPayload(payload)) return true;
      final ack = payload['ackMessageSeq'];
      if (ack is int && ack > 0) {
        _session?.acceptAck(ack);
      }
      return true;
    }

    if (_degraded) return true;

    // Legacy frames from an older relay: a complete IPC body without the
    // v4 envelope fields.
    if (!payload.containsKey('messageSeq') &&
        !payload.containsKey('fragmentCount')) {
      final data = payload['dataBase64'];
      if (data is String) {
        final message = parseIpcBody(Uint8List.fromList(base64.decode(data)));
        if (message != null) _onIpc(message);
      }
      return true;
    }

    final assembler = _assembler;
    if (assembler == null) return true; // frames before bridge-ready: drop

    switch (assembler.accept(payload)) {
      case RpcFrameComplete(:final messageSeq, :final bytes):
        final message = parseIpcBody(bytes);
        if (message != null) _onIpc(message);
        _sendAck(messageSeq);
      case RpcFrameDuplicate(:final ackMessageSeq):
        if (ackMessageSeq != null) _sendAck(ackMessageSeq);
      case RpcFrameIncomplete():
        break;
      case RpcFrameFault(:final reason, :final terminal):
        // Non-terminal faults (identity mismatches) are dropped (web
        // `processInbound`: only `fault.terminal` triggers `enterDegraded`).
        if (terminal) _degrade(reason);
    }
    return true;
  }

  void _sendAck(int ackMessageSeq) {
    _session?.queueAck(ackMessageSeq);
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
        // 203 carries a structured error object; formatIpcError handles it.
        final id = message.id;
        if (id != null) _pending.remove(id)?.call(message);
      case IpcResponse.eventFire:
        final id = message.id;
        if (id != null) _eventHandlers[id]?.call(message.data);
    }
  }

  /// Queues outbound IPC until relay ready + desktop Initialize (web parity).
  void _sendWhenReady(void Function() send) {
    if (_degraded) return;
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

  /// Terminal transport fault: stop sending, fail pending calls, surface the
  /// reason on [onBridgeError] (web `enterDegraded`).
  void _degrade(String reason) {
    if (_degraded) return;
    _degraded = true;
    _degradeReason = reason;
    _outboundQueue.clear();
    final pending = Map<int, void Function(IpcMessage)>.of(_pending);
    _pending.clear();
    for (final handler in pending.values) {
      handler(IpcMessage(type: IpcResponse.promiseError, data: reason));
    }
    _failChannelReady(StateError(reason));
    if (!_onBridgeErrorController.isClosed) {
      _onBridgeErrorController.add(reason);
    }
  }

  /// Reason the transport degraded with, if any.
  String? get degradeReason => _degradeReason;

  /// Replays all unacknowledged outbound frames after a relay reconnect
  /// (web `BDr` → `replayUnacknowledged`).
  void replayUnacknowledged() {
    if (_degraded) return;
    _session?.replayUnacknowledged();
  }

  /// Cancels an in-flight IPC promise (web `IpcRequest.promiseCancel`).
  void cancelCall(int requestId) {
    final writer = IpcWriter()
      ..writeValue([IpcRequest.promiseCancel, requestId])
      ..writeValue(null);
    _sendWhenReady(() => _sendBody(writer.takeBytes()));
  }

  /// Sends one IPC message body via the reliable outbound frame session.
  void _sendBody(Uint8List ipcBody) {
    _session?.reserveMessage(ipcBody);
  }

  /// Calls `channel.method(arg)` and resolves with the response data.
  Future<Object?> call(String channel, String method, [Object? arg]) {
    if (_degraded) {
      return Future.error(StateError(_degradeReason ?? 'bridge degraded'));
    }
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
    _session?.dispose();
    _onReadyController.close();
    _onInitializeController.close();
    _onBridgeErrorController.close();
    _failChannelReady(StateError('RpcBridge disposed'));
  }
}
