/// Emits `mobile-diagnostic` relay payloads (web `A` / `j` in `zOr`).
///
/// The desktop uses these events to diagnose the phone's connection state,
/// visibility, online status, and hidden duration.
class MobileDiagnosticReporter {
  MobileDiagnosticReporter(this.sendPayload, {int Function()? now})
      : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final void Function(Map<String, dynamic> payload) sendPayload;
  final int Function() _now;

  String? _lastPairStatusKey;
  int? _hiddenStartedAt;

  void emit({
    required String event,
    required String state,
    String? previousState,
    String? pairStatus,
    int? closeCode,
    String? closeReason,
    bool? wasClean,
    bool? wasPaired,
    String? visibilityState,
    bool? online,
    int? hiddenDurationMs,
    String? failureReason,
    String? failureMessage,
  }) {
    sendPayload({
      'zcode_type': 'mobile-diagnostic',
      'event': event,
      'timestamp': _now(),
      'state': state,
      if (previousState != null) 'previousState': previousState,
      if (pairStatus != null) 'pairStatus': pairStatus,
      if (closeCode != null) 'closeCode': closeCode,
      if (closeReason != null) 'closeReason': closeReason,
      if (wasClean != null) 'wasClean': wasClean,
      if (wasPaired != null) 'wasPaired': wasPaired,
      'visibilityState': visibilityState ?? 'visible',
      'online': online ?? true,
      if (hiddenDurationMs != null) 'hiddenDurationMs': hiddenDurationMs,
      if (failureReason != null) 'failureReason': failureReason,
      if (failureMessage != null) 'failureMessage': failureMessage,
    });
  }

  /// Deduplicates pair-status events by `state:pairStatus` (web `lastPairStatusDiagnostic`).
  void pairStatus({
    required String state,
    required String pairStatus,
    String? previousState,
    bool? online,
  }) {
    final key = '$state:$pairStatus';
    if (key == _lastPairStatusKey) return;
    _lastPairStatusKey = key;
    emit(
      event: 'pair-status',
      state: state,
      previousState: previousState,
      pairStatus: pairStatus,
      online: online,
    );
  }

  /// Tracks hidden duration across suspend/resume transitions (web `hiddenStartedAt`).
  void setVisibility(bool visible, {required String state, bool? online}) {
    final now = _now();
    int? hiddenDuration;
    if (!visible) {
      _hiddenStartedAt = now;
    } else {
      final started = _hiddenStartedAt;
      _hiddenStartedAt = null;
      if (started != null) hiddenDuration = now - started;
    }
    emit(
      event: 'visibility',
      state: state,
      visibilityState: visible ? 'visible' : 'hidden',
      online: online,
      hiddenDurationMs: hiddenDuration,
    );
  }

  void failure({
    required String state,
    required String reason,
    String? message,
    bool? online,
  }) {
    emit(
      event: 'failure',
      state: state,
      failureReason: reason,
      failureMessage: message,
      online: online,
    );
  }
}
