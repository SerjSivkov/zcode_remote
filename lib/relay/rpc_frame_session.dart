import 'dart:async';
import 'dart:typed_data';

import 'rpc_frame_transport.dart';

/// Outbound reliable frame session (web v4.2.1 `QTr`).
///
/// The web client keeps every sent physical `rpc-frame` in a replay buffer
/// until the relay acknowledges its `messageSeq`. On reconnection it replays
/// unacknowledged frames from the beginning of each message; when the buffer
/// fills or stays unacknowledged too long, the session degrades instead of
/// silently losing data.
///
/// Wire format and limits come from [encodeRpcFrames] /
/// [rpcFrameSessionDefaults]; the buffer/grace/watermark behaviour mirrors
/// `QTr`, `GTr` and `KTr` in the web bundle.
class RpcFrameSessionConfig {
  const RpcFrameSessionConfig({
    this.saturationHighWaterMarkBytes = 1024 * 1024,
    this.saturationLowWaterMarkBytes = 256 * 1024,
    this.replayBufferMaxBytes = 2 * rpcMaxMessageBytes,
    this.replayBufferGraceMs = 45000,
  })  : assert(saturationHighWaterMarkBytes > 0),
        assert(saturationLowWaterMarkBytes >= 0),
        assert(saturationLowWaterMarkBytes <= saturationHighWaterMarkBytes),
        assert(replayBufferMaxBytes > 0),
        assert(replayBufferGraceMs > 0);

  /// Buffer size above which new messages are withheld (backpressure).
  final int saturationHighWaterMarkBytes;

  /// Buffer size below which backpressure is released.
  final int saturationLowWaterMarkBytes;

  /// Hard cap on retained unacknowledged bytes before terminal degradation.
  final int replayBufferMaxBytes;

  /// Maximum time an unacknowledged message or pending ACK may sit in the
  /// buffer before terminal degradation.
  final int replayBufferGraceMs;
}

const rpcFrameSessionDefaults = RpcFrameSessionConfig();

/// Reason the outbound session degraded (web `enterDegraded` fault).
class RpcFrameSessionFault {
  const RpcFrameSessionFault(this.reasonCode, {this.messageSeq});

  final String reasonCode;
  final int? messageSeq;

  @override
  String toString() => messageSeq == null
      ? reasonCode
      : '$reasonCode (messageSeq=$messageSeq)';
}

/// Failure emitted when [sendFrame] throws or returns `false`.
class RpcFrameSendException implements Exception {
  const RpcFrameSendException([this.cause]);

  final Object? cause;

  @override
  String toString() => 'RpcFrameSendException: $cause';
}

class _OutboundBatch {
  _OutboundBatch({
    required this.messageSeq,
    required this.frames,
    required this.outerBytes,
    required this.queuedAt,
  });

  final int messageSeq;
  final List<Map<String, dynamic>> frames;
  final int outerBytes;
  final int queuedAt;
  int nextFrameIndex = 0;
}

/// Owns the outbound half of a v4 `rpc-frame` bridge.
///
/// Callbacks:
///  * [sendFrame] actually writes a physical frame (or `rpc-frame-ack`) to
///    the relay socket; returning `false` or throwing degrades the session.
///  * [measureFrameBytes] measures the serialized relay envelope; defaults to
///    the worst-case [rpcEnvelopeBytes] used by the web client.
///  * [onDegraded] fires once with the terminal fault reason.
///  * [onSaturated] / [onDrained] track backpressure transitions.
class RpcFrameSession {
  RpcFrameSession({
    required this.identity,
    required this.sendFrame,
    this.sendAckFrame,
    this.config = rpcFrameSessionDefaults,
    int Function(Map<String, dynamic> frame)? measureFrameBytes,
    int Function()? now,
    this._onDegraded,
    this._onSaturated,
    this._onDrained,
  })  : _measureFrameBytes = measureFrameBytes ??
            ((frame) => rpcEnvelopeBytes(frame)),
        _now = now ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _refreshDeadline();
  }

  final BridgeIdentity identity;
  final bool Function(Map<String, dynamic> frame) sendFrame;
  final bool Function(Map<String, dynamic> frame)? sendAckFrame;
  final RpcFrameSessionConfig config;
  final int Function(Map<String, dynamic> frame) _measureFrameBytes;
  final int Function() _now;
  final void Function(RpcFrameSessionFault fault)? _onDegraded;
  final void Function()? _onSaturated;
  final void Function()? _onDrained;

  int _nextPhysicalSeq = 1;
  int _nextMessageSeq = 1;
  int _highestFullySentMessageSeq = 0;
  int _lastAckedMessageSeq = 0;
  int _unacknowledgedByteCount = 0;
  int _pendingAckMessageSeq = 0;
  int? _pendingAckQueuedAt;
  bool _saturated = false;
  bool _degraded = false;
  bool _disposed = false;
  bool _flushing = false;
  final List<_OutboundBatch> _batches = [];

  Timer? _deadlineTimer;

  int get nextPhysicalSeq => _nextPhysicalSeq;
  int get nextMessageSeq => _nextMessageSeq;
  int get lastAckedMessageSeq => _lastAckedMessageSeq;
  int get unacknowledgedBytes => _unacknowledgedByteCount;
  bool get isSaturated => _saturated;
  bool get isDegraded => _degraded;

  /// True while the web `GTr` cursor still has unsent physical frames.
  bool get _hasUnsentFrames {
    for (final batch in _batches) {
      if (batch.nextFrameIndex < batch.frames.length) return true;
    }
    return false;
  }

  /// Selects the oldest outstanding replay or pending ACK deadline (web `KTr`).
  ({int deadline, RpcFrameSessionFault fault})? _selectDeadline() {
    final oldestData = _batches.isNotEmpty ? _batches.first : null;
    final pendingAck = _pendingAckQueuedAt == null
        ? null
        : (
            queuedAt: _pendingAckQueuedAt!,
            messageSeq: _pendingAckMessageSeq,
          );
    if (oldestData == null && pendingAck == null) return null;
    if (pendingAck != null &&
        (oldestData == null ||
            pendingAck.queuedAt <= oldestData.queuedAt)) {
      return (
        deadline: pendingAck.queuedAt + config.replayBufferGraceMs + 1,
        fault: RpcFrameSessionFault(
          'remote.rpcFrame.ackGraceExceeded',
          messageSeq: pendingAck.messageSeq,
        ),
      );
    }
    return (
      deadline: oldestData!.queuedAt + config.replayBufferGraceMs + 1,
      fault: RpcFrameSessionFault(
        'remote.rpcFrame.replayGraceExceeded',
        messageSeq: oldestData.messageSeq,
      ),
    );
  }

  void _refreshDeadline() {
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    if (_disposed || _degraded) return;
    final selected = _selectDeadline();
    if (selected == null) return;
    final delay = selected.deadline - _now();
    _deadlineTimer = Timer(
      Duration(milliseconds: delay > 0 ? delay : 0),
      () {
        _deadlineTimer = null;
        if (_disposed || _degraded) return;
        final current = _selectDeadline();
        if (current == null || _now() < current.deadline) {
          _refreshDeadline();
        } else {
          _degrade(current.fault);
        }
      },
    );
  }

  /// Encodes one IPC message body and queues its physical frames for sending.
  ///
  /// Returns the allocated `messageSeq`, or `null` if the message could not be
  /// encoded, exceeded the replay buffer cap, or the session is not active.
  int? reserveMessage(Uint8List message) {
    if (_disposed || _degraded) return null;
    _checkDeadline();
    if (_disposed || _degraded) return null;

    List<Map<String, dynamic>> frames;
    try {
      frames = encodeRpcFrames(
        message,
        identity: identity,
        firstPhysicalSeq: _nextPhysicalSeq,
        messageSeq: _nextMessageSeq,
      );
    } on RpcFrameEncodingError catch (e) {
      _degrade(RpcFrameSessionFault(e.reasonCode));
      return null;
    }

    var outerBytes = 0;
    try {
      for (final frame in frames) {
        final size = _measureFrameBytes(frame);
        if (size <= 0 || size > rpcMaxPhysicalFrameBytes) {
          throw const FormatException('invalid final envelope byte count');
        }
        outerBytes += size;
      }
    } on FormatException {
      _degrade(const RpcFrameSessionFault('remote.rpcFrame.outerMeterFailed'));
      return null;
    }

    if (_unacknowledgedByteCount + outerBytes > config.replayBufferMaxBytes) {
      _degrade(RpcFrameSessionFault(
        'remote.rpcFrame.replayBufferExceeded',
        messageSeq: _nextMessageSeq,
      ));
      return null;
    }

    final messageSeq = _nextMessageSeq;
    _batches.add(_OutboundBatch(
      messageSeq: messageSeq,
      frames: frames,
      outerBytes: outerBytes,
      queuedAt: _now(),
    ));
    _unacknowledgedByteCount += outerBytes;
    _nextMessageSeq += 1;
    _nextPhysicalSeq = (frames.last['seq']! as int) + 1;
    if (!_saturated && _unacknowledgedByteCount > config.saturationHighWaterMarkBytes) {
      _saturated = true;
      _onSaturated?.call();
    }
    _refreshDeadline();
    flushPendingFrames();
    return _degraded ? null : messageSeq;
  }

  /// Queues an acknowledgement for the highest completed inbound message.
  void queueAck(int ackMessageSeq) {
    if (_disposed || _degraded) return;
    if (_pendingAckMessageSeq == 0) {
      _pendingAckMessageSeq = ackMessageSeq;
      _pendingAckQueuedAt = _now();
    } else if (ackMessageSeq > _pendingAckMessageSeq) {
      _pendingAckMessageSeq = ackMessageSeq;
    }
    _refreshDeadline();
    flushPendingFrames();
  }

  bool _checkDeadline() {
    if (_disposed || _degraded) return false;
    final selected = _selectDeadline();
    if (selected == null || _now() < selected.deadline) return false;
    _degrade(selected.fault);
    return true;
  }

  bool _invokeSend(Map<String, dynamic> frame) {
    try {
      final value = sendFrame(frame);
      if (value == false) {
        _degrade(const RpcFrameSessionFault('remote.rpcFrame.sendFailed'));
        return false;
      }
      return true;
    } catch (_) {
      _degrade(const RpcFrameSessionFault('remote.rpcFrame.sendFailed'));
      return false;
    }
  }

  /// Sends pending ACKs and unsent frames in order (web `flushPendingFrames`).
  bool flushPendingFrames() {
    if (_disposed || _degraded || _checkDeadline() || _flushing) return false;
    _flushing = true;
    var allSent = true;
    try {
      while (!_disposed && !_degraded) {
        if (_checkDeadline()) {
          allSent = false;
          break;
        }
        if (_pendingAckMessageSeq != 0) {
          final ackSeq = _pendingAckMessageSeq;
          final ackFrame = <String, dynamic>{
            'zcode_type': 'rpc-frame-ack',
            ...identity.toEnvelope(),
            'ackMessageSeq': ackSeq,
          };
      bool sent;
      try {
        sent = (sendAckFrame ?? sendFrame)(ackFrame) != false;
      } catch (_) {
        sent = false;
      }
      if (!sent) {
        _degrade(const RpcFrameSessionFault('remote.rpcFrame.sendFailed'));
      }
          if (!sent || _degraded || _disposed) {
            allSent = false;
            break;
          }
          if (_pendingAckMessageSeq == ackSeq) {
            _pendingAckMessageSeq = 0;
            _pendingAckQueuedAt = null;
            _refreshDeadline();
          }
          continue;
        }
        if (!_hasUnsentFrames) break;
        final batch = _batches.firstWhere(
          (b) => b.nextFrameIndex < b.frames.length,
        );
        final frame = batch.frames[batch.nextFrameIndex];
        final sent = _invokeSend(frame);
        if (!sent || _degraded || _disposed) {
          allSent = false;
          break;
        }
        batch.nextFrameIndex += 1;
        if (batch.nextFrameIndex == batch.frames.length) {
          _highestFullySentMessageSeq =
              _highestFullySentMessageSeq > batch.messageSeq
                  ? _highestFullySentMessageSeq
                  : batch.messageSeq;
        }
      }
    } finally {
      _flushing = false;
    }
    return !_disposed && !_degraded && allSent && _pendingAckMessageSeq == 0;
  }

  /// Rewinds every outstanding batch and resends from its first frame (web
  /// `replayUnacknowledged`). Called when the relay transport reconnects.
  bool replayUnacknowledged() {
    if (_disposed || _degraded || _checkDeadline()) return false;
    for (final batch in _batches) {
      batch.nextFrameIndex = 0;
    }
    return flushPendingFrames();
  }

  /// Processes an inbound `rpc-frame-ack` (web `processAck`).
  void acceptAck(int ackMessageSeq) {
    if (_disposed || _degraded || ackMessageSeq <= _lastAckedMessageSeq) return;
    if (ackMessageSeq > _highestFullySentMessageSeq) {
      _degrade(RpcFrameSessionFault(
        'remote.rpcFrame.futureAck',
        messageSeq: ackMessageSeq,
      ));
      return;
    }
    var releasedBytes = 0;
    while (_batches.isNotEmpty && _batches.first.messageSeq <= ackMessageSeq) {
      releasedBytes += _batches.removeAt(0).outerBytes;
    }
    _unacknowledgedByteCount = _unacknowledgedByteCount - releasedBytes;
    if (_unacknowledgedByteCount < 0) _unacknowledgedByteCount = 0;
    _lastAckedMessageSeq = ackMessageSeq;
    _refreshDeadline();
    if (_saturated && _unacknowledgedByteCount <= config.saturationLowWaterMarkBytes) {
      _saturated = false;
      _onDrained?.call();
    }
  }

  void _degrade(RpcFrameSessionFault fault) {
    if (_disposed || _degraded) return;
    _degraded = true;
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    _batches.clear();
    _pendingAckMessageSeq = 0;
    _pendingAckQueuedAt = null;
    _unacknowledgedByteCount = 0;
    _saturated = false;
    _onDegraded?.call(fault);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    _batches.clear();
  }
}
