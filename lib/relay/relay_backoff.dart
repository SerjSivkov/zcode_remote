import 'dart:async';
import 'dart:math';

/// Exponential reconnect backoff (web `or`: initial 500 ms, max 10 s,
/// jitter 20%) plus the bridge-rebuild retry ladder (`[1s, 2s, 5s]`).
class RelayBackoff {
  RelayBackoff({
    this.initialMs = 500,
    this.maxMs = 10000,
    this.jitter = 0.2,
    double Function()? random,
  })  : assert(initialMs > 0),
        assert(maxMs >= initialMs),
        assert(jitter >= 0 && jitter <= 1),
        _random = random ?? (() => Random().nextDouble()),
        _currentMs = initialMs;

  final int initialMs;
  final int maxMs;
  final double jitter;
  final double Function() _random;

  int _currentMs;

  /// Next delay with jitter, doubling the base up to [maxMs] (web `nextDelay`).
  int nextDelay() {
    final base = _currentMs;
    _currentMs = min(maxMs, _currentMs * 2);
    final spread = (base * jitter).round();
    final offset = ((_random() * 2 - 1) * spread).round();
    return base + offset;
  }

  void reset() => _currentMs = initialMs;

  /// Raw uniform random in [0, 1), shared with protocol-level jittered delays.
  double randomDouble() => _random();

  /// Delay for the Nth bridge-rebuild retry (web `vDr`/`xDr`).
  static int? bridgeRebuildDelay(int attempt) {
    const ladder = [1000, 2000, 5000];
    return attempt < ladder.length ? ladder[attempt] : null;
  }
}

/// Heartbeat with ACK timeout (web `dt`).
///
/// Periodically sends `pair_status_query`; if no `pair_status_ack` arrives
/// within [ackTimeoutMs], invokes [onTimeout] and stops until restarted.
class RelayHeartbeat {
  RelayHeartbeat({
    required this.onPing,
    required this.onTimeout,
    this.intervalMs = 10000,
    this.ackTimeoutMs = 3000,
    this.jitterMs = 0,
    double Function()? random,
  })  : assert(intervalMs > 0),
        assert(ackTimeoutMs > 0),
        _random = random ?? (() => Random().nextDouble());

  void Function() onPing;
  void Function() onTimeout;
  final int intervalMs;
  final int ackTimeoutMs;
  final int jitterMs;
  final double Function() _random;

  Timer? _pingTimer;
  Timer? _ackTimer;

  bool _running = false;

  bool get isRunning => _running;

  /// Binds callbacks after construction (for RelayClient's initializer list).
  void bind({
    required void Function() onPing,
    required void Function() onTimeout,
  }) {
    this.onPing = onPing;
    this.onTimeout = onTimeout;
  }

  /// Starts or restarts the heartbeat and marks the current ACK as fresh.
  void start() {
    stop();
    _running = true;
    _sendPing();
  }

  /// Called when a `pair_status_ack` is received from the relay.
  void acknowledged() {
    if (!_running) return;
    _ackTimer?.cancel();
    _ackTimer = null;
    _scheduleNextPing();
  }

  void stop() {
    _running = false;
    _pingTimer?.cancel();
    _pingTimer = null;
    _ackTimer?.cancel();
    _ackTimer = null;
  }

  void _sendPing() {
    if (!_running) return;
    onPing();
    _ackTimer?.cancel();
    _ackTimer = Timer(Duration(milliseconds: ackTimeoutMs), () {
      _ackTimer = null;
      if (!_running) return;
      stop();
      onTimeout();
    });
  }

  void _scheduleNextPing() {
    _pingTimer?.cancel();
    final jitter = jitterMs > 0
        ? ((_random() * 2 - 1) * jitterMs).round()
        : 0;
    final delay = max(1, intervalMs + jitter);
    _pingTimer = Timer(Duration(milliseconds: delay), _sendPing);
  }
}
