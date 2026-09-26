import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'models/remote_task.dart';
import 'rpc_bridge.dart';

/// Connection lifecycle of the relay client.
enum RelayState {
  idle,
  connecting,
  authenticating,
  waiting, // authenticated, desktop not currently paired
  paired, // authenticated and desktop online
  failed,
}

/// A native client for the zcode remote-control relay.
///
/// Protocol (reconstructed from the web client and verified against the live
/// relay):
///  1. Open `wss://<host>/ws?mid=<deviceMid>`.
///  2. Send `auth_init` with `role: terminal` and `device_sid`.
///  3. Server replies `auth_challenge` with a `nonce`.
///  4. Reply `auth_response` with
///     `proof = base64url(HMAC_SHA256(key=hash, "<nonce>|terminal|<sid>"))`.
///  5. Server replies `auth_ack` with `pair_status`.
///  6. Over the `data` channel, send
///     `{zcode_type: workspace-list-request, requestId}` and receive
///     `workspace-list-response`.
///
/// This client intentionally implements only the read-only monitoring subset.
/// The binary `rpc-frame` bridge (per-task message/diff streaming) is not
/// implemented — that content stays in the WebView.
class RelayClient {
  RelayClient({
    required this.host,
    required this.deviceSid,
    required this.passHash,
    required this.deviceMid,
    required this.appVersion,
  });

  /// Relay host, e.g. `zcode.z.ai`.
  final String host;

  /// From the link `sid`.
  final String deviceSid;

  /// From the link `hash` — the HMAC key.
  final String passHash;

  /// From the link `mid`.
  final String deviceMid;

  /// From the link `app_version`.
  final String appVersion;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _heartbeat;
  Timer? _refreshTimer;
  bool _disposed = false;
  int _requestSeq = 0;

  final _stateController = StreamController<RelayState>.broadcast();
  final _snapshotController =
      StreamController<WorkspaceListSnapshot>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  RelayState _state = RelayState.idle;

  /// Active RPC bridges keyed by bridgeSessionId.
  final _bridges = <String, RpcBridge>{};
  int _bridgeGenerationSeq = 0;

  /// Opens an RPC bridge for [workspaceKey] (optionally scoped to [taskId]).
  ///
  /// The bridge tunnels the desktop's VS Code IPC channel over `rpc-frame`
  /// payloads. Returns the bridge so callers can `call`/`listen` once the
  /// relay sends `workspace-bridge-ready` and the desktop sends `Initialize`.
  RpcBridge openBridge(String workspaceKey, {String? taskId}) {
    _bridgeGenerationSeq += 1;
    final bridge = RpcBridge(
      workspaceKey: workspaceKey,
      taskId: taskId,
      openBridgeGeneration: _bridgeGenerationSeq,
      sendPayload: _sendData,
    );
    _bridges[bridge.bridgeSessionId] = bridge;
    bridge.open();
    return bridge;
  }

  void closeBridge(RpcBridge bridge) {
    _bridges.remove(bridge.bridgeSessionId);
  }

  /// Tells the desktop which workspace/task the mobile UI is viewing (web parity).
  void updateMobileViewState(String workspaceKey, {String? activeTaskId}) {
    _sendData({
      'zcode_type': 'mobile-view-state-update',
      'viewState': {
        'activeWorkspaceKey': workspaceKey,
        if (activeTaskId != null && activeTaskId.isNotEmpty)
          'activeTaskId': activeTaskId,
        'updatedAt': _now(),
      },
      'deviceInfo': {
        'platform': 'mobile',
        'version': appVersion.isEmpty ? 'mobile' : appVersion,
        'name': 'zcode-remote-mobile',
      },
    });
  }

  void _sendData(Map<String, dynamic> payload) {
    _send({'type': 'data', 'payload': payload, 'client_ts': _now()});
  }

  /// Connection state changes.
  Stream<RelayState> get stateStream => _stateController.stream;

  /// Workspace/task snapshots as they arrive.
  Stream<WorkspaceListSnapshot> get snapshotStream =>
      _snapshotController.stream;

  /// Relay-level error messages.
  Stream<String> get errorStream => _errorController.stream;

  RelayState get state => _state;

  void _setState(RelayState next) {
    if (_disposed || _state == next) return;
    _state = next;
    _stateController.add(next);
  }

  Uri get _wsUri => Uri(
        scheme: 'wss',
        host: host,
        path: '/ws',
        queryParameters: {'mid': deviceMid},
      );

  /// `base64url(HMAC-SHA256(key=passHash, "{nonce}|{role}|{sid}"))`.
  String _proof(String nonce, String role) {
    final mac = Hmac(sha256, utf8.encode(passHash));
    final digest = mac.convert(utf8.encode('$nonce|$role|$deviceSid'));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  /// Test-only access to the proof algorithm (kept pure-Dart on purpose).
  String debugProof(String nonce, String role) => _proof(nonce, role);

  void connect() {
    if (_disposed) return;
    _cleanupSocket();
    _setState(RelayState.connecting);
    try {
      final channel = WebSocketChannel.connect(_wsUri);
      _channel = channel;
      _sub = channel.stream.listen(
        _onMessage,
        onError: (Object e) => _onSocketError(e.toString()),
        onDone: _onSocketDone,
        cancelOnError: false,
      );
      _sendAuthInit();
    } catch (e) {
      _onSocketError('connect failed: $e');
    }
  }

  void _sendAuthInit() {
    _setState(RelayState.authenticating);
    _send({
      'type': 'auth_init',
      'role': 'terminal',
      'device_sid': deviceSid,
      'meta': {
        'platform': 'web',
        'version': appVersion.isEmpty ? 'web' : appVersion,
        'name': 'zcode-remote-mobile',
      },
      'client_ts': _now(),
    });
  }

  void _onMessage(dynamic raw) {
    final text = raw is String ? raw : utf8.decode(raw as List<int>);
    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    switch (msg['type']) {
      case 'auth_challenge':
        final nonce = msg['nonce'] as String? ?? '';
        _send({
          'type': 'auth_response',
          'device_sid': deviceSid,
          'proof': _proof(nonce, 'terminal'),
          'client_ts': _now(),
        });
      case 'auth_ack':
        _applyPairStatus(msg['pair_status'] as String?);
        _startHeartbeat();
        _requestWorkspaceList();
        _startAutoRefresh();
      case 'pair_status_ack':
        _applyPairStatus(msg['pair_status'] as String?);
      case 'data':
        _handleData(msg['payload']);
      case 'error':
        final code = msg['code'] ?? '';
        final message = msg['message'] ?? '';
        _errorController.add('relay error: $code $message');
    }
  }

  void _applyPairStatus(String? status) {
    if (status == 'matched') {
      _setState(RelayState.paired);
    } else {
      _setState(RelayState.waiting);
    }
  }

  void _handleData(Object? payload) {
    if (payload is! Map<String, dynamic>) return;

    final ztype = payload['zcode_type'];

    // Bridge lifecycle (before / alongside rpc-frame traffic).
    if (ztype == 'workspace-bridge-ready' ||
        ztype == 'workspace-bridge-error' ||
        ztype == 'bridge-degraded') {
      final sid = payload['bridgeSessionId'];
      if (sid is String) {
        final bridge = _bridges[sid];
        if (bridge != null) {
          if (ztype == 'workspace-bridge-ready') {
            bridge.acceptBridgeReady(payload);
            updateMobileViewState(
              bridge.workspaceKey,
              activeTaskId: bridge.effectiveTaskId,
            );
          } else if (ztype == 'workspace-bridge-error') {
            bridge.acceptBridgeError(payload);
          } else {
            bridge.acceptBridgeDegraded(payload);
          }
        }
      }
      return;
    }

    // Route bridge traffic (rpc-frame / rpc-frame-ack) to the owning bridge.
    if (ztype == 'rpc-frame' || ztype == 'rpc-frame-ack') {
      final sid = payload['bridgeSessionId'];
      if (sid is String) {
        _bridges[sid]?.acceptPayload(payload);
      }
      return;
    }

    if (ztype == 'app-error') {
      final reason = payload['reason'] ?? payload['error'] ?? 'app error';
      final error = payload['requestId'] != null
          ? '$reason (${payload['error'] ?? ''})'
          : reason.toString();
      _errorController.add('relay app-error: $error');
      return;
    }

    if (payload['zcode_type'] == 'workspace-list-response' ||
        payload['zcode_type'] == 'workspace-list-updated') {
      final result = payload['result'];
      if (result is Map<String, dynamic>) {
        _snapshotController.add(WorkspaceListSnapshot.fromResult(result));
      }
    }
  }

  /// Ask the desktop for the current workspace/task list.
  void refresh() => _requestWorkspaceList();

  void _requestWorkspaceList() {
    _requestSeq += 1;
    _send({
      'type': 'data',
      'payload': {
        'zcode_type': 'workspace-list-request',
        'requestId': 'req_${_now()}_$_requestSeq',
      },
      'client_ts': _now(),
    });
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 10), (_) {
      _send({
        'type': 'pair_status_query',
        'device_sid': deviceSid,
        'client_ts': _now(),
      });
    });
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _requestWorkspaceList(),
    );
  }

  void _send(Map<String, dynamic> msg) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(msg));
    } catch (e) {
      _onSocketError('send failed: $e');
    }
  }

  void _onSocketError(String message) {
    if (_disposed) return;
    _errorController.add(message);
    _setState(RelayState.failed);
  }

  void _onSocketDone() {
    if (_disposed) return;
    _setState(RelayState.failed);
  }

  int _now() => DateTime.now().millisecondsSinceEpoch;

  void _cleanupSocket() {
    _heartbeat?.cancel();
    _refreshTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
  }

  Future<void> dispose() async {
    _disposed = true;
    _cleanupSocket();
    await _stateController.close();
    await _snapshotController.close();
    await _errorController.close();
  }
}
