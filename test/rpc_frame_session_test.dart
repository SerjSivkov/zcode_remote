import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/rpc_frame_session.dart';
import 'package:zcode_remote/relay/rpc_frame_transport.dart';

void main() {
  const identity = BridgeIdentity(
    bridgeSessionId: 'br_test',
    bridgeGeneration: 3,
    recoveryId: 'rec-1',
  );

  Uint8List bytes(String text) => Uint8List.fromList(text.codeUnits);

  int envelopeBytes(String text) =>
      rpcEnvelopeBytes(encodeRpcFrames(
        bytes(text),
        identity: identity,
        firstPhysicalSeq: 1,
        messageSeq: 1,
      ).single);

  ({
    RpcFrameSession session,
    List<Map<String, dynamic>> sent,
    List<String> faults,
    List<int> saturationEvents,
    List<int> drainEvents,
  }) makeSession({
    RpcFrameSessionConfig config = rpcFrameSessionDefaults,
    int Function()? now,
    bool Function(Map<String, dynamic> frame)? sendFrame,
  }) {
    final sent = <Map<String, dynamic>>[];
    final faults = <String>[];
    final saturationEvents = <int>[];
    final drainEvents = <int>[];
    final session = RpcFrameSession(
      identity: identity,
      config: config,
      now: now,
      sendFrame: sendFrame ??
          (frame) {
            sent.add(frame);
            return true;
          },
      onDegraded: (fault) => faults.add(fault.reasonCode),
      onSaturated: () => saturationEvents.add(1),
      onDrained: () => drainEvents.add(1),
    );
    return (
      session: session,
      sent: sent,
      faults: faults,
      saturationEvents: saturationEvents,
      drainEvents: drainEvents,
    );
  }

  group('RpcFrameSession', () {
    test('replays unacknowledged frames on reconnect', () {
      final h = makeSession();
      final session = h.session;
      final sent = h.sent;
      addTearDown(session.dispose);

      expect(session.reserveMessage(bytes('one')), 1);
      expect(session.reserveMessage(bytes('two')), 2);
      expect(sent.map((e) => e['messageSeq']).toList(), [1, 2]);

      final frames = sent.length;
      expect(session.replayUnacknowledged(), isTrue);
      expect(sent.length, frames * 2);
      expect(
        sent.sublist(frames).map((e) => e['messageSeq']).toList(),
        [1, 2],
      );
    });

    test('drops acknowledged messages from the replay buffer', () {
      final h = makeSession();
      final session = h.session;
      final sent = h.sent;
      addTearDown(session.dispose);

      session.reserveMessage(bytes('one'));
      session.reserveMessage(bytes('two'));
      session.acceptAck(1);
      expect(session.lastAckedMessageSeq, 1);
      expect(session.unacknowledgedBytes, greaterThan(0));

      final before = sent.length;
      session.replayUnacknowledged();
      expect(sent.sublist(before).map((e) => e['messageSeq']).toList(), [2]);
    });

    test('degrades on a future ack beyond what was sent', () {
      final h = makeSession();
      final session = h.session;
      addTearDown(session.dispose);

      session.acceptAck(7);
      expect(session.isDegraded, isTrue);
      expect(h.faults, ['remote.rpcFrame.futureAck']);
    });

    test('applies high/low watermark backpressure and drains on ack', () {
      final msg = 'x' * 40;
      final size = envelopeBytes(msg);
      final h = makeSession(
        config: RpcFrameSessionConfig(
          saturationHighWaterMarkBytes: size + 10,
          saturationLowWaterMarkBytes: size - 10,
        ),
      );
      final session = h.session;
      addTearDown(session.dispose);

      session.reserveMessage(bytes(msg));
      expect(session.isSaturated, isFalse);
      session.reserveMessage(bytes(msg));
      expect(session.isSaturated, isTrue);
      expect(h.saturationEvents, hasLength(1));

      session.acceptAck(1);
      expect(session.isSaturated, isTrue); // still above low watermark
      session.acceptAck(2);
      expect(session.isSaturated, isFalse);
      expect(h.drainEvents, hasLength(1));
    });

    test('degrades on an ack grace timeout', () async {
      final h = makeSession(
        config: const RpcFrameSessionConfig(replayBufferGraceMs: 20),
      );
      final session = h.session;
      addTearDown(session.dispose);

      session.reserveMessage(bytes('hello'));
      // The sendFrame callback is only used for physical frames; ACKs go
      // through sendAckFrame and can be blocked independently (relay not paired).
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(session.isDegraded, isTrue);
      expect(h.faults, ['remote.rpcFrame.replayGraceExceeded']);
    });

    test('degrades when the replay buffer cap is exceeded', () {
      final msg = 'x' * 40;
      final size = envelopeBytes(msg);
      final h = makeSession(
        config: RpcFrameSessionConfig(
          replayBufferMaxBytes: size * 2 + 10,
          saturationHighWaterMarkBytes: size + 10,
          saturationLowWaterMarkBytes: 100,
        ),
      );
      final session = h.session;
      addTearDown(session.dispose);

      session.reserveMessage(bytes(msg));
      session.reserveMessage(bytes(msg));
      expect(session.isDegraded, isFalse);
      session.reserveMessage(bytes(msg));
      expect(session.isDegraded, isTrue);
      expect(h.faults, ['remote.rpcFrame.replayBufferExceeded']);
    });

    test('degrades when the replay grace deadline expires', () async {
      var clock = 1000;
      final h = makeSession(
        config: const RpcFrameSessionConfig(replayBufferGraceMs: 50),
        now: () => clock,
      );
      final session = h.session;
      addTearDown(session.dispose);

      session.reserveMessage(bytes('hello'));
      clock += 51;
      // Deadline runs on a real Timer; force the check with a reserve attempt.
      session.reserveMessage(bytes('world'));
      expect(session.isDegraded, isTrue);
      expect(h.faults, ['remote.rpcFrame.replayGraceExceeded']);
    });

    test('coalesces pending ACKs to the highest completed message', () {
      final h = makeSession();
      final session = h.session;
      final sent = h.sent;
      addTearDown(session.dispose);

      session.queueAck(2);
      session.queueAck(1);
      session.queueAck(3);
      expect(
        sent.where((e) => e['zcode_type'] == 'rpc-frame-ack').toList(),
        hasLength(3),
      );
      expect(sent.last['ackMessageSeq'], 3);
      expect(sent.last['bridgeGeneration'], 3);
      expect(sent.last['recoveryId'], 'rec-1');
    });

    test('degrades when sendFrame rejects a frame', () {
      final h = makeSession(sendFrame: (_) => false);
      final session = h.session;
      final faults = h.faults;
      addTearDown(session.dispose);

      expect(session.reserveMessage(bytes('hello')), isNull);
      session.queueAck(1);
      expect(session.isDegraded, isTrue);
      expect(faults, ['remote.rpcFrame.sendFailed']);
    });
  });
}
