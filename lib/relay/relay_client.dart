import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';

import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'models/remote_task.dart';
import 'controller_task_list.dart';
import 'relay_backoff.dart';
import 'relay_requests.dart';
import 'ipc_codec.dart';
import 'mobile_device_info.dart';
import 'mobile_diagnostics.dart';
import '../utils/relay_diagnostic_log.dart';
import 'mobile_task_view.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';
import 'rpc_frame_transport.dart';
import 'zcode_auth.dart';

/// Connection lifecycle of the relay client.
enum RelayState {
  idle,
  connecting,
  authenticating,
  reconnecting,
  waiting, // authenticated, desktop not currently paired
  paired, // authenticated and desktop online
  failed,
}

/// Configuration for the v4 relay lifecycle (mirrors `gDr` in web v4.2.1).
class RelayClientConfig {
  const RelayClientConfig({
    this.heartbeatIntervalMs = 10000,
    this.heartbeatAckTimeoutMs = 3000,
    this.waitingTimeoutMs = 30000,
    this.desktopOfflineGraceMs = 15000,
    this.handshakeTimeoutMs = 10000,
    this.backoffInitialMs = 500,
    this.backoffMaxMs = 10000,
    this.reconnectEnabled = true,
  });

  final int heartbeatIntervalMs;
  final int heartbeatAckTimeoutMs;
  final int waitingTimeoutMs;
  final int desktopOfflineGraceMs;
  final int handshakeTimeoutMs;
  final int backoffInitialMs;
  final int backoffMaxMs;
  final bool reconnectEnabled;
}

/// A native client for the zcode remote-control relay (web v4.2.3 `ws2`).
///
/// Protocol:
///  1. Exchange the ZCode JWT for a short-lived relay token via
///     `POST /api/v1/remote/token` with `{"role":"terminal"}`.
///  2. Open `wss://<host>/api/v1/remote/ws2?token=<relayToken>&mid=<deviceMid>`.
///  3. On `open`, send `auth_init` with `device_sid` and `meta`.
///  4. Server replies `auth_ack` with `pair_status`, then
///     `pair_status_query` / `pair_status_ack` keep the pairing alive.
///  5. Request `workspace-list-request` and open per-task bridges over
///     `workspace-bridge-open` + `rpc-frame` (see [RpcBridge]).
///
/// Lifecycle parity with web v4.2.3: exponential reconnect backoff, heartbeat
/// ACK timeout, `waiting_terminal` handling with waiting grace,
/// `DEVICE_OFFLINE` / `INTERNAL` recovery, socket generation guards, token
/// refresh on 401, and the 1 MiB physical envelope limit.
class RelayClient {
  RelayClient({
    required this.host,
    required this.deviceSid,
    required this.deviceMid,
    required this.appVersion,
    this.jwt,
    this.passHash = '',
    this.config = const RelayClientConfig(),
    this.healthCheck,
    double Function()? random,
    MobileDeviceInfo? deviceInfo,
    ZcodeAuthService? authService,
  })  : _deviceInfo = deviceInfo ??
            MobileDeviceInfo.capture(appVersion: appVersion),
        _auth = authService ?? ZcodeAuthService(),
        _backoff = RelayBackoff(
          initialMs: config.backoffInitialMs,
          maxMs: config.backoffMaxMs,
          random: random,
        ),
        _heartbeat = RelayHeartbeat(
          onPing: () {},
          onTimeout: () {},
          intervalMs: config.heartbeatIntervalMs,
          ackTimeoutMs: config.heartbeatAckTimeoutMs,
          random: random,
        ) {
    _heartbeat.bind(
      onPing: _sendPairStatusQuery,
      onTimeout: _onHeartbeatTimeout,
    );
    _taskViewReporter = MobileTaskViewReporter(_sendData);
    _diagnostics = MobileDiagnosticReporter(_sendData);
    _requests = RelayRequestRegistry(
      sendPayload: (payload) {
        _sendData(payload);
        return _channel != null;
      },
    );
  }

  /// Stable id for this terminal session (web `terminalClientSessionId`).
  final String terminalClientSessionId = RelayRequestRegistry.newRequestId(
    'terminal-page',
  );

  /// Last `recoveryId` echoed by a bridge-ready response, reused when
  /// reopening a bridge after a relay reconnect (web `f`).
  String? _recoveryId;
  DateTime? _lastKickedAt;

  /// Relay host, e.g. `zcode.z.ai`.
  final String host;

  /// From the link `sid`.
  final String deviceSid;

  /// Legacy link `hash` (unused by `ws2`, kept for backwards compatibility).
  final String passHash;

  /// ZCode JWT used to mint short-lived `ws2` relay tokens.
  final String? jwt;

  /// From the link `mid`.
  final String deviceMid;

  /// From the link `app_version`.
  final String appVersion;

  final RelayClientConfig config;
  final ZcodeAuthService _auth;

  /// Optional pre-connect reachability probe; when it fails the client goes
  /// straight to `failed` with «no network» instead of hanging on `connecting`.
  final Future<bool> Function(String host)? healthCheck;
  final MobileDeviceInfo _deviceInfo;
  final RelayBackoff _backoff;
  late final RelayHeartbeat _heartbeat;
  late final RelayRequestRegistry _requests;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  ConnectivityResult? _lastConnectivity;
  Timer? _refreshTimer;
  bool _autoRefreshEnabled = true;
  Timer? _reconnectTimer;
  Timer? _waitingTimer;
  Timer? _handshakeTimer;
  Timer? _desktopOfflineTimer;
  bool _disposed = false;
  bool _intentionallyClosed = false;
  bool _authenticated = false;
  bool _suspended = false;
  bool _wasPaired = false;
  bool _hadPairedSession = false;
  int _socketGeneration = 0;
  int _requestSeq = 0;

  final _stateController = StreamController<RelayState>.broadcast();
  final _snapshotController =
      StreamController<WorkspaceListSnapshot>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  RelayState _state = RelayState.idle;

  /// Desktop version reported by `bootstrap-response`, if the desktop
  /// supports it (web `desktopAppVersion` check).
  String? desktopAppVersion;

  /// Active RPC bridges keyed by bridgeSessionId.
  final _bridges = <String, RpcBridge>{};
  RpcBridge? _controllerBridge;
  List<Map<String, dynamic>>? _controllerItems;
  WorkspaceListSnapshot? _lastSnapshot;
  bool _controllerLoading = false;
  bool _controllerLoaded = false;
  late final MobileTaskViewReporter _taskViewReporter;
  late final MobileDiagnosticReporter _diagnostics;
  int _bridgeGenerationSeq = 0;

  /// Opens an RPC bridge for [workspaceKey] (optionally scoped to [taskId]).
  ///
  /// The bridge tunnels the desktop's VS Code IPC channel over `rpc-frame`
  /// payloads. Returns the bridge so callers can `call`/`listen` once the
  /// relay sends `workspace-bridge-ready` and the desktop sends `Initialize`.
  RpcBridge openBridge(
    String workspaceKey, {
    String? taskId,
    String? taskHostId,
    Map<String, Object?>? project,
  }) {
    _bridgeGenerationSeq += 1;
    final openRequestId = RelayRequestRegistry.newRequestId('workspace-bridge');
    final bridge = RpcBridge(
      workspaceKey: workspaceKey,
      taskId: taskId,
      openBridgeGeneration: _bridgeGenerationSeq,
      terminalClientSessionId: terminalClientSessionId,
      recoveryId: _recoveryId,
      taskHostId: taskHostId,
      project: project,
      openRequestId: openRequestId,
      sendPayload: _sendData,
    );
    _bridges[bridge.bridgeSessionId] = bridge;
    requestBridgeOpen(bridge).then((response) {
      final readyBridge = response['bridge'];
      final recovery = readyBridge is Map
          ? (readyBridge['recoveryId'] ?? response['recoveryId'])
          : response['recoveryId'];
      if (recovery is String && recovery.isNotEmpty) {
        _recoveryId = recovery;
      }
    }).catchError((Object _) {
      // Bridge errors are surfaced on RpcBridge.onBridgeError / request future.
    });
    return bridge;
  }

  void closeBridge(RpcBridge bridge) {
    _bridges.remove(bridge.bridgeSessionId);
    if (identical(_controllerBridge, bridge)) {
      _controllerBridge = null;
      _controllerLoaded = false;
    }
    bridge.dispose();
  }

  /// Loads the full task/chat list through the `window-controller` RPC
  /// channel, which is how web v4.2.3+ populates the sidebar.
  ///
  /// The relay's `workspace-list-response` carries only the active workspace
  /// context; `workspace-bridge-open` requires a preceding `bootstrap-request`
  /// sharing [terminalClientSessionId], which [ensureControllerLoaded] sends
  /// before opening the bridge.
  Future<void> ensureControllerLoaded({
    WorkspaceListSnapshot? snapshot,
    bool force = false,
  }) async {
    if (_controllerLoading || (_controllerLoaded && !force)) return;
    final snap = snapshot ?? _lastSnapshot;
    if (snap == null || !_authenticated || _disposed) return;
    final workspaceKey = snap.activeWorkspaceKey ??
        (snap.workspaces.isNotEmpty ? snap.workspaces.first.workspacePath : null);
    if (workspaceKey == null || workspaceKey.isEmpty) return;

    _controllerLoading = true;
    try {
      // A fresh terminal session is only created by bootstrap-request; opening
      // a bridge with an unknown terminalClientSessionId is rejected by the
      // desktop with "Terminal page session has ended; bootstrap is required."
      // Web v4.2.3 calls bootstrap before opening the bridge; sending the
      // workspace-list poll after bootstrap also refreshes the active context.
      await requestBootstrap(timeoutMs: 10000);
      if (_disposed || !_authenticated) return;
      _requestWorkspaceList();

      final bridge = openBridge(workspaceKey);
      _controllerBridge = bridge;
      await bridge.channelReady.timeout(const Duration(seconds: 15));
      if (_disposed || !identical(_controllerBridge, bridge)) return;

      Object? response;
      try {
        response = await bridge
            .call(
              RpcChannels.windowController,
              'listTaskList',
              controllerTaskListQuery(snap.workspaces),
            )
            .timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('[relay] listTaskList host query failed: $e');
        response = await bridge
            .call(
              RpcChannels.windowController,
              'listTaskList',
              controllerScopedTaskListQuery(snap.workspaces),
            )
            .timeout(const Duration(seconds: 15));
      }
      if (_disposed || !identical(_controllerBridge, bridge)) return;
      final items = parseControllerTaskList(response);
      debugPrint('[relay] controller listTaskList items=${items.length}');
      relayDiagnosticLog.log('controller-tasks', {'items': items.length});
      _controllerItems = items;
      final current = _lastSnapshot;
      if (current != null) {
        final merged = current.withControllerItems(items);
        _lastSnapshot = merged;
        _snapshotController.add(merged);
      }
      _controllerLoaded = true;
    } catch (e) {
      debugPrint('[relay] controller task load failed: $e');
      relayDiagnosticLog.log('controller-tasks-error', {'error': e.toString()});
    } finally {
      _controllerLoading = false;
    }
  }

  /// Sends a `workspace-bridge-open` request correlated by `requestId`
  /// (web `ue` / `ne`).
  Future<Map<String, dynamic>> requestBridgeOpen(RpcBridge bridge) =>
      _requests.request(
        {
          'zcode_type': 'workspace-bridge-open',
          'terminalClientSessionId': terminalClientSessionId,
          'requestId': bridge.openRequestId,
          'bridgeSessionId': bridge.bridgeSessionId,
          'bridgeGeneration': bridge.openBridgeGeneration,
          if (bridge.recoveryId != null && bridge.recoveryId!.isNotEmpty)
            'recoveryId': bridge.recoveryId,
          'workspaceKey': bridge.workspaceKey,
          if (bridge.taskId != null) 'taskId': bridge.taskId,
          if (bridge.taskHostId != null) 'taskHostId': bridge.taskHostId,
          if (bridge.project != null) 'project': bridge.project,
        },
        (response) =>
            response['zcode_type'] == 'workspace-bridge-ready' &&
            response['bridgeSessionId'] == bridge.bridgeSessionId,
      );

  /// Replays unacknowledged frames on all active bridges after a reconnect.
  void _replayBridges() {
    for (final bridge in _bridges.values) {
      bridge.replayUnacknowledged();
    }
  }

  /// Tells the desktop which workspace/task the mobile UI is viewing (web parity).
  void updateMobileViewState(String workspaceKey, {String? activeTaskId}) {
    _taskViewReporter.updateView(workspaceKey, activeTaskId: activeTaskId);
    _sendData({
      'zcode_type': 'mobile-view-state-update',
      'viewState': {
        'activeWorkspaceKey': workspaceKey,
        if (activeTaskId != null && activeTaskId.isNotEmpty)
          'activeTaskId': activeTaskId,
        'updatedAt': _now(),
      },
      'deviceInfo': _deviceInfo.toJson(),
    });
  }

  void _sendData(Map<String, dynamic> payload) {
    // ws2 requires `auth_init` to be the first frame on a new socket. Sending
    // mobile-diagnostic / state-transition payloads before auth_ack makes the
    // relay reject the handshake with AUTH_FAILED.
    if (!_authenticated) return;
    _send({'type': 'data', 'payload': payload, 'client_ts': _nowSec()});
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
    final previous = _state;
    _state = next;
    debugPrint('[relay] state ${_stateName(previous)} -> ${_stateName(next)}');
    relayDiagnosticLog.log('state', {
      'from': _stateName(previous),
      'to': _stateName(next),
    });
    _stateController.add(next);
    _diagnostics.emit(
      event: 'state-transition',
      state: _stateName(next),
      previousState: _stateName(previous),
    );
  }

  static String _stateName(RelayState state) => switch (state) {
        RelayState.idle => 'idle',
        RelayState.connecting => 'connecting',
        RelayState.authenticating => 'authenticating',
        RelayState.reconnecting => 'reconnecting',
        RelayState.waiting => 'waiting',
        RelayState.paired => 'paired',
        RelayState.failed => 'error',
      };

  Uri wsUri(String relayToken) => Uri(
        scheme: 'wss',
        host: host,
        path: '/api/v1/remote/ws2',
        queryParameters: {
          'token': relayToken,
          'mid': deviceMid,
        },
      );

  /// Mints a fresh one-time relay token for every socket connection.
  ///
  /// The ws2 relay rejects reused tokens with `code=1013` ("This connection
  /// token has expired or was already used"), so never cache the token across
  /// connections (web v4.2.3 calls `getToken()` inside `connect()`).
  /// Transient network failures are retried with short backoff because the
  /// relay edge occasionally resets TLS handshakes.
  Future<String> _acquireRelayToken() async {
    final jwt = this.jwt ?? await _auth.loadSession().then((s) => s?.jwt);
    if (jwt == null || jwt.isEmpty) {
      throw const ZcodeAuthException('auth-required', 'No ZCode JWT available');
    }
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final token = await _auth
            .relayToken(host, jwt)
            .timeout(const Duration(seconds: 15));
        relayDiagnosticLog.log('relay-token', {'fetched': true});
        return token;
      } on ZcodeAuthException catch (e) {
        if (e.reason == 'auth-required') rethrow;
        lastError = e;
      } catch (e) {
        lastError = e;
      }
      debugPrint('[relay] relay-token attempt ${attempt + 1} failed: $lastError');
      if (attempt < 2) {
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
    throw ZcodeAuthException('relay-unavailable', lastError.toString());
  }

  /// Starts the connection (manual reconnect resets the backoff).
  void connect() {
    if (_disposed) return;
    _intentionallyClosed = false;
    _cancelReconnect();
    _backoff.reset();
    final probe = healthCheck;
    if (probe != null) {
      _setState(RelayState.connecting);
      probe(host).then((reachable) {
        if (_disposed || _intentionallyClosed) return;
        if (!reachable) {
          _errorController.add('no-network: Relay host $host is unreachable');
          _enterFailed('no-network', 'No network connection to $host');
          return;
        }
        _connectSocket();
      }).catchError((Object _) {
        if (_disposed || _intentionallyClosed) return;
        _errorController.add('no-network: Relay host $host is unreachable');
        _enterFailed('no-network', 'No network connection to $host');
      });
      return;
    }
    _connectSocket();
  }

  void _connectSocket() {
    if (_disposed || _intentionallyClosed) return;
    _cleanupSocket();
    final generation = ++_socketGeneration;
    _authenticated = false;
    _setState(_wasPaired ? RelayState.reconnecting : RelayState.connecting);
    _acquireRelayToken().then((token) async {
      if (_disposed || _intentionallyClosed || generation != _socketGeneration) return;
      try {
        final uri = wsUri(token);
        // Use `WebSocket.connect` + `IOWebSocketChannel` (matching the web
        // `open` event and the on-device probe): on Android, sending auth_init
        // from `channel.ready` on `WebSocketChannel.connect(uri)` raced the
        // actual socket open and the relay answered AUTH_FAILED.
        final ws = await WebSocket.connect(
          uri.toString(),
          headers: const {},
        ).timeout(const Duration(seconds: 15));
        if (_disposed || _intentionallyClosed || generation != _socketGeneration) {
          await ws.close();
          return;
        }
        final channel = IOWebSocketChannel(ws);
        _channel = channel;
        _sub = channel.stream.listen(
          (message) => _onMessage(message, generation),
          onError: (Object e) => _onSocketError(e.toString(), generation),
          onDone: () => _onSocketDone(generation),
          cancelOnError: false,
        );
        // Send after subscribing, matching the on-device probe that reliably
        // gets auth_ack. Avoids racing the first frame on Android's dart:io.
        _sendAuthInit();
        _handshakeTimer = Timer(
          Duration(milliseconds: config.handshakeTimeoutMs),
          () {
            if (generation == _socketGeneration && !_intentionallyClosed) {
              _scheduleReconnect();
            }
          },
        );
      } catch (e) {
        _onSocketError('connect failed: $e', generation);
      }
    }).catchError((Object e) {
      if (_disposed || _intentionallyClosed || generation != _socketGeneration) return;
      final reason = e is ZcodeAuthException ? e.reason : 'relay-unavailable';
      _errorController.add('$reason: ${e.toString()}');
      _enterFailed(reason, e.toString());
    });
  }

  void _sendAuthInit() {
    _setState(RelayState.authenticating);
    // The ws2 relay rejects multi-field `meta` with WRONG_PARAM/AUTH_FAILED
    // (confirmed against the live server: any two keys fail, one key or none
    // returns auth_ack), so keep the handshake minimal.
    _send({
      'type': 'auth_init',
      'device_sid': deviceSid,
      'meta': {'platform': 'web'},
      'client_ts': _nowSec(),
    });
  }

  void _onMessage(dynamic raw, int generation) {
    if (_disposed || generation != _socketGeneration) return;
    final text = raw is String ? raw : utf8.decode(raw as List<int>);
    // Physical envelope limit from web `wss` frame handler.
    if (utf8.encode(text).length > rpcMaxPhysicalFrameBytes) {
      _errorController.add('remote.rpcFrame.envelopeTooLarge');
      return;
    }
    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    switch (msg['type']) {
      case 'auth_ack':
        debugPrint('[relay] auth_ack pair_status=${msg['pair_status']}');
        if (msg['device_sid'] is String &&
            msg['device_sid'] != deviceSid) {
          return;
        }
        _authenticated = true;
        _handshakeTimer?.cancel();
        _handshakeTimer = null;
        _backoff.reset();
        _lastKickedAt = null;
        _applyPairStatus(msg['pair_status'] as String?);
        _requestWorkspaceList();
        _startAutoRefresh();
      case 'pair_status_ack':
        if (!_authenticated) return;
        _heartbeat.acknowledged();
        _applyPairStatus(msg['pair_status'] as String?);
      case 'data':
        if (!_authenticated) return;
        _handleData(msg['payload']);
      case 'error':
        debugPrint("[relay] relay error: ${msg['code']} ${msg['message']}");
        _handleRelayError(msg['code']?.toString() ?? '', msg['message']?.toString() ?? '');
    }
  }

  void _applyPairStatus(String? status) {
    if (_suspended) return;
    _diagnostics.pairStatus(
      state: _stateName(_state),
      pairStatus: status ?? 'unknown',
    );
    if (status == 'matched') {
      _cancelWaitingTimer();
      _cancelDesktopOfflineTimer();
      _backoff.reset();
      if (_state != RelayState.paired) {
        final wasReconnect = _wasPaired;
        _setState(RelayState.paired);
        _wasPaired = true;
        _hadPairedSession = true;
        if (!_suspended) _heartbeat.start();
        if (wasReconnect) _replayBridges();
      }
    } else if (status == 'waiting' || status == 'waiting_terminal') {
      _setState(RelayState.waiting);
      if (!_suspended) _heartbeat.start();
      if (!_wasPaired) _startWaitingTimer();
    } else {
      _setState(RelayState.waiting);
    }
  }

  void _handleRelayError(String code, String message) {
    switch (code) {
      case 'KICKED':
        // Web v4.2.3 retries KICKED once after a short jittered delay (the
        // desktop's recover-start can briefly take over the same device_sid)
        // and only treats a second kick within 60s as a terminal conflict.
        final now = DateTime.now();
        final repeat =
            _lastKickedAt != null && now.difference(_lastKickedAt!) < const Duration(seconds: 60);
        _lastKickedAt = now;
        if (!repeat && config.reconnectEnabled) {
          final jitter = (_backoff.randomDouble() * 3000).floor();
          _scheduleReconnect(delayMs: 2000 + jitter);
          return;
        }
        _enterFailed('session-conflict', message.isEmpty ? code : message);
      case 'AUTH_FAILED':
      case 'WRONG_PARAM':
        // Web 4.2.3 re-mints an OAuth JWT on AUTH_FAILED (its `switchAccount()`
        // flow). The relay can reject a stale/invalidated JWT with AUTH_FAILED
        // even though the desktop device_sid belongs to the user, so offer a
        // fresh sign-in instead of a terminal failure.
        _enterFailed('auth-required', message.isEmpty ? code : message);
      case 'DEVICE_OFFLINE':
        _errorController.add(message.isEmpty ? code : message);
        _wasPaired = false;
        _cancelWaitingTimer();
        _startDesktopOfflineTimer(message.isEmpty ? code : message);
        _scheduleReconnect();
      case 'INTERNAL':
        _errorController.add(message.isEmpty ? code : message);
        if (_state == RelayState.paired ||
            (_hadPairedSession && _state == RelayState.waiting)) {
          _cancelReconnect();
          _cancelDesktopOfflineTimer();
          _setState(RelayState.waiting);
          _heartbeat.start();
        } else {
          _wasPaired = false;
          _scheduleReconnect();
        }
      default:
        _enterFailed('relay-unavailable', message.isEmpty ? code : message);
    }
  }

  void _startWaitingTimer() {
    _waitingTimer ??= Timer(
      Duration(milliseconds: config.waitingTimeoutMs),
      () {
        _waitingTimer = null;
        if (_state == RelayState.waiting) {
          _enterFailed(
            'desktop-disconnected',
            'Desktop did not match this mobile connection before the waiting timeout.',
          );
        }
      },
    );
  }

  void _startDesktopOfflineTimer(String message) {
    _desktopOfflineTimer ??= Timer(
      Duration(milliseconds: config.desktopOfflineGraceMs),
      () {
        _desktopOfflineTimer = null;
        _enterFailed('desktop-disconnected', message);
      },
    );
  }

  void _onHeartbeatTimeout() {
    _cancelWaitingTimer();
    _cancelReconnect();
    final delay = _backoff.nextDelay();
    _closeSocket();
    _setState(RelayState.reconnecting);
    if (delay > 0 && config.reconnectEnabled) {
      _reconnectTimer = Timer(Duration(milliseconds: delay), () {
        _reconnectTimer = null;
        if (!_intentionallyClosed) _connectSocket();
      });
    } else {
      _connectSocket();
    }
  }

  void _scheduleReconnect({int? delayMs}) {
    if (_disposed || _intentionallyClosed || _reconnectTimer != null) return;
    if (!config.reconnectEnabled) {
      _enterFailed('relay-unavailable', 'Relay disconnected');
      return;
    }
    final delay = delayMs ?? _backoff.nextDelay();
    _closeSocket();
    _setState(RelayState.reconnecting);
    _reconnectTimer = Timer(Duration(milliseconds: delay), () {
      _reconnectTimer = null;
      if (!_intentionallyClosed) {
        _wasPaired = false;
        _connectSocket();
      }
    });
  }

  void _enterFailed(String reason, String message) {
    debugPrint('[relay] failed: $reason $message');
    if (_disposed) return;
    _intentionallyClosed = true;
    _cancelReconnect();
    _cancelWaitingTimer();
    _cancelDesktopOfflineTimer();
    _heartbeat.stop();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _errorController.add('$reason ${message.isNotEmpty ? message : ''}'.trim());
    _diagnostics.failure(
      state: _stateName(_state),
      reason: reason,
      message: message,
    );
    _setState(RelayState.failed);
    _closeSocket();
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
            _taskViewReporter.setBridge(bridge);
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

    if (ztype == 'mobile-task-view-request') {
      _taskViewReporter.acceptRequest(payload);
      return;
    }

    // Correlate request/response pairs (bootstrap, bridge open, reconnect...).
    relayDiagnosticLog.log('data', {'zcode_type': ztype ?? 'unknown'});
    if (_requests.acceptPayload(payload)) return;
    if (ztype == 'bootstrap-response') {
      final result = asStringKeyedMap(payload['result']) ?? payload;
      final version = result['desktopAppVersion']?.toString().trim();
      if (version != null && version.isNotEmpty) {
        desktopAppVersion = version;
      }
    }

    if (ztype == 'app-error') {
      final reason = payload['reason'] ?? payload['error'] ?? 'app error';
      final error = payload['requestId'] != null
          ? '$reason (${payload['error'] ?? ''})'
          : reason.toString();
      _errorController.add('relay app-error: $error');
      return;
    }

    if (ztype == 'workspace-list-response' ||
        ztype == 'workspace-list-updated') {
      final result = payload['result'];
      if (result is Map<String, dynamic>) {
        var snap = WorkspaceListSnapshot.fromResult(result);
        final items = _controllerItems;
        if (items != null) {
          snap = snap.withControllerItems(items);
        }
        _lastSnapshot = snap;
        _snapshotController.add(snap);
        if (snap.controllerItems != null) {
          unawaited(ensureControllerLoaded(snapshot: snap));
        }
      }
    }
  }

  /// Requests the desktop bootstrap state (web `ie`).
  Future<Map<String, dynamic>> requestBootstrap({int? timeoutMs}) =>
      _requests.request(
        {
          'zcode_type': 'bootstrap-request',
          'requestId': RelayRequestRegistry.newRequestId('bootstrap'),
          'terminalClientSessionId': terminalClientSessionId,
        },
        (response) => response['zcode_type'] == 'bootstrap-response',
        timeoutMs: timeoutMs,
      );

  /// Requests a workspace reconnect after a degraded bridge (web `le`).
  Future<Map<String, dynamic>> requestWorkspaceReconnect(
    String workspaceKey, {
    int? timeoutMs,
  }) =>
      _requests.request(
        {
          'zcode_type': 'workspace-reconnect-request',
          'requestId': RelayRequestRegistry.newRequestId('workspace-reconnect'),
          'terminalClientSessionId': terminalClientSessionId,
          'workspaceKey': workspaceKey,
        },
        (response) =>
            response['zcode_type'] == 'workspace-reconnect-response' &&
            response['workspaceKey'] == workspaceKey,
        timeoutMs: timeoutMs,
      );

  /// Reports visibility/diagnostic event to the desktop.
  void reportVisibility(bool visible) =>
      _diagnostics.setVisibility(visible, state: _stateName(_state));

  /// Watches Wi-Fi ↔ LTE / offline ↔ online transitions and reconnects the
  /// relay while preserving [terminalClientSessionId] and bridge `recoveryId`.
  /// Starts listening for network interface changes (Wi-Fi ↔ LTE).
  void watchConnectivity() {
    _connectivitySub?.cancel();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      if (_disposed) return;
      final current = results.firstOrNull ?? ConnectivityResult.none;
      final previous = _lastConnectivity;
      _lastConnectivity = current;
      if (previous == null) return;
      if (current == previous) return;
      if (current == ConnectivityResult.none) {
        _diagnostics.emit(
          event: 'connectivity',
          state: _stateName(_state),
          online: false,
        );
        return;
      }
      _diagnostics.emit(
        event: 'connectivity',
        state: _stateName(_state),
        online: true,
      );
      _cancelReconnect();
      _wasPaired = _authenticated;
      _connectSocket();
    });
  }

  /// Suspends relay polling, heartbeat and view reporting when the app goes
  /// to the background (web `suspend()` on `visibilitychange`/`pagehide`).
  void suspendForBackground() {
    _suspended = true;
    _heartbeat.stop();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _taskViewReporter.suspend();
    _diagnostics.setVisibility(false, state: _stateName(_state));
  }

  /// Resumes polling and recovers the connection when the app returns to the
  /// foreground (web `recoverConnection()` on `resume`/`pageshow`).
  void resumeFromBackground() {
    if (!_suspended) return;
    _suspended = false;
    _diagnostics.setVisibility(true, state: _stateName(_state));
    if (!_intentionallyClosed && _authenticated && _state != RelayState.paired) {
      _cancelReconnect();
      _connectSocket();
    } else if (_authenticated) {
      _startAutoRefresh();
      _heartbeat.start();
    }
  }

  /// Suspends the reported mobile view (background / app paused).
  void suspendMobileView() => _taskViewReporter.suspend();

  /// Reports a bridge-disconnected state to the desktop.
  void mobileViewDisconnected() => _taskViewReporter.disconnected();

  /// Pauses periodic `workspace-list-request` polling while the Live screen
  /// is not visible; heartbeat keeps the relay pairing alive.
  void setAutoRefreshEnabled(bool enabled) {
    _autoRefreshEnabled = enabled;
    if (enabled && _authenticated && _refreshTimer == null) {
      _startAutoRefresh();
    } else if (!enabled) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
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
      'client_ts': _nowSec(),
    });
  }

  void _sendPairStatusQuery() {
    _send({
      'type': 'pair_status_query',
      'device_sid': deviceSid,
      'client_ts': _nowSec(),
    });
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    if (!_autoRefreshEnabled || _suspended) return;
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _requestWorkspaceList(),
    );
  }

  void _send(Map<String, dynamic> msg) {
    final channel = _channel;
    if (channel == null) return;
    try {
      final json = jsonEncode(msg);
      if (utf8.encode(json).length > rpcMaxPhysicalFrameBytes) return;
      channel.sink.add(json);
    } catch (e) {
      _onSocketError('send failed: $e', _socketGeneration);
    }
  }

  void _onSocketError(String message, int generation) {
    if (_disposed || generation != _socketGeneration) return;
    debugPrint('[relay] socket error: $message');
    _errorController.add(message);
    // A 401 on the ws2 upgrade means the relay token (and therefore the JWT
    // behind it) was rejected. Retrying with the same JWT only produces an
    // endless 401 storm on both the phone and desktop, so surface the web
    // `switchAccount()` prompt instead.
    if (message.contains('HTTP status code: 401')) {
      _enterFailed('auth-required', 'Relay rejected the ZCode session (401)');
      return;
    }
    _scheduleReconnect();
  }

  void _onSocketDone(int generation) {
    if (_disposed || generation != _socketGeneration) return;
    _scheduleReconnect();
  }

  int _now() => DateTime.now().millisecondsSinceEpoch;

  /// Web v4.2.3 sends `client_ts` in epoch seconds (`Math.floor(Date.now()/1e3)`,
  /// schema max 253402300799); milliseconds are rejected with AUTH_FAILED.
  int _nowSec() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _cancelWaitingTimer() {
    _waitingTimer?.cancel();
    _waitingTimer = null;
  }

  void _cancelDesktopOfflineTimer() {
    _desktopOfflineTimer?.cancel();
    _desktopOfflineTimer = null;
  }

  void _cleanupSocket() {
    _heartbeat.stop();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _handshakeTimer?.cancel();
    _handshakeTimer = null;
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
    _controllerItems = null;
    _controllerLoaded = false;
    _controllerLoading = false;
    final controllerBridge = _controllerBridge;
    _controllerBridge = null;
    if (controllerBridge != null) {
      closeBridge(controllerBridge);
    }
  }

  /// Closes the relay socket and stops automatic reconnection.
  void close() {
    _intentionallyClosed = true;
    _cancelReconnect();
    _cancelWaitingTimer();
    _cancelDesktopOfflineTimer();
    _cleanupSocket();
    _setState(RelayState.idle);
  }

  void _closeSocket() {
    _cleanupSocket();
    _authenticated = false;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _intentionallyClosed = true;
    _cancelReconnect();
    _cancelWaitingTimer();
    _cancelDesktopOfflineTimer();
    _requests.dispose();
    _cleanupSocket();
    for (final bridge in _bridges.values) {
      bridge.dispose();
    }
    _bridges.clear();
    await _stateController.close();
    await _snapshotController.close();
    await _errorController.close();
  }
}
