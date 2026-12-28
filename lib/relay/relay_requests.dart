import 'dart:async';

/// Correlation of relay `data` requests by `requestId` (web v4.2.1 `cDr`).
///
/// The web client waits for a matching `zcode_type` + `requestId` response
/// (e.g. `bootstrap-request` → `bootstrap-response`,
/// `workspace-bridge-open` → `workspace-bridge-ready`), times out after
/// `timeoutMs` (default 10 s), and rejects on `app-error` /
/// `workspace-bridge-error` carrying the same `requestId`.
class RelayRequestRegistry {
  RelayRequestRegistry({
    required this.sendPayload,
    this.timeoutMs = 10000,
  });

  final bool Function(Map<String, dynamic> payload) sendPayload;
  final int timeoutMs;
  final Map<String, _PendingRequest> _pending = {};

  /// Generates a unique `requestId` for [kind] (web `Z9`).
  static String newRequestId(String kind, [int? suffix]) =>
      '$kind-${suffix ?? DateTime.now().microsecondsSinceEpoch}';

  /// Sends [request] and resolves with the first response matching [isMatch].
  Future<Map<String, dynamic>> request(
    Map<String, dynamic> request,
    bool Function(Map<String, dynamic> response) isMatch, {
    int? timeoutMs,
  }) {
    final requestId = request['requestId']?.toString();
    if (requestId == null || requestId.isEmpty) {
      return Future.error(ArgumentError.value(requestId, 'requestId'));
    }
    final completer = Completer<Map<String, dynamic>>();
    final timer = Timer(Duration(milliseconds: timeoutMs ?? this.timeoutMs), () {
      _pending.remove(requestId);
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('desktop-bootstrap-timeout: Desktop did not respond in time.'),
        );
      }
    });
    _pending[requestId] = _PendingRequest(
      request: request,
      isMatch: isMatch,
      completer: completer,
      timer: timer,
    );
    if (!sendPayload(request)) {
      timer.cancel();
      _pending.remove(requestId);
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('relay-unavailable: Transport is not ready to send payload.'),
        );
      }
    }
    return completer.future;
  }

  /// Feeds an inbound `data` payload; returns true if it settled a request.
  bool acceptPayload(Map<String, dynamic> payload) {
    final errorTypes = {'app-error', 'workspace-bridge-error'};
    final requestId = payload['requestId']?.toString();
    if (requestId != null && errorTypes.contains(payload['zcode_type'])) {
      final pending = _pending.remove(requestId);
      if (pending == null) return false;
      pending.timer.cancel();
      if (!pending.completer.isCompleted) {
        pending.completer.completeError(
          StateError('${payload['reason'] ?? 'app-error'} ${payload['error'] ?? ''}'.trim()),
        );
      }
      return true;
    }
    for (final entry in _pending.entries) {
      if (entry.value.request['requestId'] == requestId &&
          entry.value.isMatch(payload)) {
        entry.value.timer.cancel();
        _pending.remove(entry.key);
        if (!entry.value.completer.isCompleted) {
          entry.value.completer.complete(payload);
        }
        return true;
      }
    }
    return false;
  }

  void rejectAll(String reason) {
    for (final pending in _pending.values) {
      pending.timer.cancel();
      if (!pending.completer.isCompleted) {
        pending.completer.completeError(StateError(reason));
      }
    }
    _pending.clear();
  }

  void dispose() => rejectAll('desktop-disconnected: Relay transport closed.');
}

class _PendingRequest {
  _PendingRequest({
    required this.request,
    required this.isMatch,
    required this.completer,
    required this.timer,
  });

  final Map<String, dynamic> request;
  final bool Function(Map<String, dynamic> response) isMatch;
  final Completer<Map<String, dynamic>> completer;
  final Timer timer;
}
