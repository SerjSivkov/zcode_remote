import 'ipc_codec.dart';
import 'rpc_bridge.dart';

/// Reports the mobile UI's active workspace/task view to the desktop
/// (web `RDr` — `mobile-task-view-request` → `mobile-task-view-update`).
///
/// The desktop can request the current view at any time (e.g. after a relay
/// reconnect) using `epoch`; responses carry an incrementing `seq`, the bridge
/// identity, and `view` (or `view: null` when suspended / backgrounded).
class MobileTaskViewReporter {
  MobileTaskViewReporter(this.sendPayload);

  final void Function(Map<String, dynamic> payload) sendPayload;

  String? _epoch;
  int _seq = 0;
  bool _ready = false;
  Map<String, dynamic>? _view;
  String? _bridgeSessionId;
  int? _bridgeGeneration;

  int get seq => _seq;
  String? get epoch => _epoch;
  Map<String, dynamic>? get view => _view;

  /// Handles the desktop's `mobile-task-view-request`.
  bool acceptRequest(Map<String, dynamic> payload) {
    if (payload['zcode_type'] != 'mobile-task-view-request') return false;
    final rawEpoch = payload['epoch'];
    final epoch = rawEpoch is num ? rawEpoch.toInt().toString() : rawEpoch?.toString();
    if (epoch == null || epoch.isEmpty) return false;
    if (epoch != _epoch) _seq = 0;
    _epoch = epoch;
    _ready = true;
    flush();
    return true;
  }

  void setBridge(RpcBridge bridge) {
    if (_bridgeSessionId == bridge.bridgeSessionId &&
        _bridgeGeneration == bridge.openBridgeGeneration) {
      return;
    }
    _bridgeSessionId = bridge.bridgeSessionId;
    _bridgeGeneration = bridge.openBridgeGeneration;
    _view = null;
    _ready = true;
    flush();
  }

  void updateView(String workspaceKey, {String? activeTaskId}) {
    _view = {
      'activeWorkspaceKey': workspaceKey,
      if (activeTaskId != null && activeTaskId.isNotEmpty)
        'activeTaskId': activeTaskId,
    };
    _ready = true;
    flush();
  }

  /// Clears the reported view (app backgrounded / suspended).
  void suspend() {
    _view = null;
    _ready = true;
    flush();
  }

  void disconnected() {
    _epoch = null;
    _ready = false;
  }

  void flush() {
    if (!_ready || _epoch == null) return;
    sendPayload({
      'zcode_type': 'mobile-task-view-update',
      'epoch': _epoch,
      'seq': ++_seq,
      if (_bridgeSessionId != null) 'bridgeSessionId': _bridgeSessionId,
      if (_bridgeGeneration != null) 'bridgeGeneration': _bridgeGeneration,
      'view': _view,
    });
  }

  static MobileTaskViewReporter? fromPayload(
    Map<String, dynamic>? payload,
    void Function(Map<String, dynamic>) sendPayload,
  ) {
    if (payload == null) return null;
    final reporter = MobileTaskViewReporter(sendPayload);
    reporter.acceptRequest(payload);
    return reporter;
  }

  static Map<String, dynamic>? parseView(Object? raw) => asStringKeyedMap(raw);
}
