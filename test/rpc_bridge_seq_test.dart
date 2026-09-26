import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/ipc_codec.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';
import 'package:zcode_remote/relay/rpc_frame_transport.dart';

void main() {
  Uint8List ipcBody(List<Object?> header, [Object? data]) {
    final writer = IpcWriter()..writeValue(header);
    if (data != null || header.length == 2) writer.writeValue(data);
    return writer.takeBytes();
  }

  Map<String, dynamic> bridgeReady(String sid, {int generation = 1}) => {
        'zcode_type': 'workspace-bridge-ready',
        'bridgeSessionId': sid,
        'bridge': {
          'bridgeSessionId': sid,
          'bridgeGeneration': generation,
        },
      };

  late RpcBridge bridge;
  late List<Map<String, dynamic>> sent;
  late List<String> bridgeErrors;
  late List<Object?> events;
  late String sid;
  late int relaySeq;
  late int relayMessageSeq;
  const listenerId = 0;

  /// Builds one inbound logical message as relay would send it (v4 envelope).
  Map<String, dynamic> relayFrame(Uint8List body) {
    relayMessageSeq += 1;
    final frames = encodeRpcFrames(
      body,
      identity: bridge.identity!,
      firstPhysicalSeq: relaySeq,
      messageSeq: relayMessageSeq,
    );
    relaySeq += frames.length;
    return frames.last;
  }

  /// All physical frames of one inbound message (multi-fragment payloads).
  List<Map<String, dynamic>> relayFrames(Uint8List body) {
    relayMessageSeq += 1;
    final frames = encodeRpcFrames(
      body,
      identity: bridge.identity!,
      firstPhysicalSeq: relaySeq,
      messageSeq: relayMessageSeq,
    );
    relaySeq += frames.length;
    return frames;
  }

  Uint8List eventBody(Object? data) =>
      ipcBody([IpcResponse.eventFire, listenerId], data);

  setUp(() {
    sent = [];
    bridgeErrors = [];
    events = [];
    relaySeq = 1;
    relayMessageSeq = 0;
    bridge = RpcBridge(
      workspaceKey: '/ws',
      openBridgeGeneration: 1,
      sendPayload: (payload) => sent.add(payload),
    );
    sid = bridge.bridgeSessionId;
    bridge.onBridgeError.listen(bridgeErrors.add);
    bridge.acceptBridgeReady(bridgeReady(sid));
    bridge.listen('zcode-session', 'onDynamicSessionEvent', events.add);
    bridge.acceptPayload(relayFrame(ipcBody([IpcResponse.initialize])));
  });

  tearDown(() => bridge.dispose());

  List<Map<String, dynamic>> outboundFrames() => [
        for (final payload in sent)
          if (payload['zcode_type'] == 'rpc-frame') payload
      ];

  List<Map<String, dynamic>> outboundAcks() => [
        for (final payload in sent)
          if (payload['zcode_type'] == 'rpc-frame-ack') payload
      ];

  test('queues outbound IPC until bridge-ready and Initialize', () {
    final queuedSent = <Map<String, dynamic>>[];
    final queued = RpcBridge(
      workspaceKey: '/ws',
      openBridgeGeneration: 2,
      sendPayload: (payload) => queuedSent.add(payload),
    );
    final queuedSid = queued.bridgeSessionId;
    expect(queuedSent, isEmpty);

    queued.listen('zcode-session', 'onDynamicSessionEvent', (_) {});
    expect(outboundFramesFrom(queuedSent), isEmpty);

    queued.acceptBridgeReady(bridgeReady(queuedSid, generation: 2));
    expect(outboundFramesFrom(queuedSent), isEmpty);

    final initFrames = encodeRpcFrames(
      ipcBody([IpcResponse.initialize]),
      identity: queued.identity!,
      firstPhysicalSeq: 1,
      messageSeq: 1,
    );
    for (final frame in initFrames) {
      queued.acceptPayload({...frame, 'bridgeSessionId': queuedSid});
    }
    final frames = outboundFramesFrom(queuedSent);
    expect(frames, isNotEmpty);
    expect(frames.first['bridgeGeneration'], 2);
    queued.dispose();
  });

  test('outbound frames carry the v4 envelope and advance seq/messageSeq',
      () {
    final frames = outboundFrames();
    expect(frames, hasLength(1));
    final frame = frames.single;
    expect(frame['bridgeSessionId'], sid);
    expect(frame['bridgeGeneration'], 1);
    expect(frame['seq'], 1);
    expect(frame['messageSeq'], 1);
    expect(frame['fragmentIndex'], 0);
    expect(frame['fragmentCount'], 1);
    expect(frame['messageBytes'], isA<int>());
    expect((frame['checksum'] as Map)['algorithm'], 'crc32');
    expect(base64.decode(frame['dataBase64'] as String), isNotEmpty);
  });

  test('delivers inbound events and acknowledges each message', () {
    bridge.acceptPayload(relayFrame(eventBody({'n': 1})));
    bridge.acceptPayload(relayFrame(eventBody({'n': 2})));

    expect(events, [
      {'n': 1},
      {'n': 2},
    ]);
    final acks = outboundAcks();
    // 1: Initialize, 2..3: the two events.
    expect(acks, hasLength(3));
    expect(acks.first['ackMessageSeq'], 1);
    expect(acks[1]['ackMessageSeq'], 2);
    expect(acks.last['ackMessageSeq'], 3);
    expect(acks.first['bridgeSessionId'], sid);
    expect(acks.first['bridgeGeneration'], 1);
  });

  test('drops replays without redelivering and re-acks', () {
    final frame = relayFrame(eventBody({'n': 1}));
    bridge.acceptPayload(frame);
    bridge.acceptPayload(frame);

    expect(events, [
      {'n': 1},
    ]);
    final acks = outboundAcks();
    // Initialize ack + complete ack + replay re-ack.
    expect(acks, hasLength(3));
    expect(acks.last['ackMessageSeq'], 2);
  });

  test('assembles multi-fragment inbound messages', () {
    // IPC bodies over ~1 MiB arrive split into physical fragments.
    final big = List<int>.generate(
      rpcMaxPhysicalFrameBytes + 65536,
      (i) => 32 + i % 90,
    );
    final body = ipcBody(
      [IpcResponse.eventFire, listenerId],
      {'text': String.fromCharCodes(big)},
    );
    final frames = relayFrames(body);
    expect(frames.length, greaterThan(1));
    for (final frame in frames) {
      bridge.acceptPayload(frame);
    }
    expect(events, hasLength(1));
    expect(
      (events.single as Map)['text'],
      String.fromCharCodes(big),
    );
    expect(outboundAcks().last['ackMessageSeq'], relayMessageSeq);
  });

  test('terminal frame faults degrade the bridge and fail pending calls',
      () async {
    // Establish in-order relay state, then skip a physical seq.
    bridge.acceptPayload(relayFrame(eventBody({'n': 1})));
    relayMessageSeq += 1;
    final gapFrames = encodeRpcFrames(
      ipcBody([IpcResponse.eventFire, listenerId], {'n': 3}),
      identity: bridge.identity!,
      firstPhysicalSeq: relaySeq + 1, // skip one physical seq
      messageSeq: relayMessageSeq,
    );
    bridge.acceptPayload(gapFrames.single);

    // onBridgeError is a broadcast stream: the listener runs on a microtask.
    await Future<void>.delayed(Duration.zero);

    expect(bridgeErrors, ['remote.rpcFrame.physicalGap']);
    expect(bridge.isDegraded, isTrue);
    expect(bridge.isChannelReady, isFalse);

    await expectLater(
      bridge.call('zcode-session', 'readSession', {}),
      throwsA(isA<StateError>()),
    );
  });

  test('drops frames of a foreign identity without degrading', () {
    final foreign = encodeRpcFrames(
      ipcBody([IpcResponse.eventFire, listenerId], {'n': 1}),
      // Same bridge session (so it routes here) but a mismatched generation:
      // the assembler drops it as a non-terminal identity fault.
      identity: BridgeIdentity(
        bridgeSessionId: sid,
        bridgeGeneration: 999,
      ),
      firstPhysicalSeq: 1,
      messageSeq: 1,
    ).single;
    final handled = bridge.acceptPayload(foreign);
    expect(handled, isTrue);
    expect(events, isEmpty);
    expect(bridgeErrors, isEmpty);
    expect(bridge.isDegraded, isFalse);
  });

  test('ignores frames from a different bridge session', () {
    final frame = relayFrame(eventBody({'n': 1}));
    final handled = bridge
        .acceptPayload({...frame, 'bridgeSessionId': 'other_sid'});
    expect(handled, isFalse);
    expect(events, isEmpty);
  });

  test('accepts legacy bare frames from an older relay', () {
    final body = ipcBody([IpcResponse.eventFire, listenerId], {'n': 42});
    final handled = bridge.acceptPayload({
      'zcode_type': 'rpc-frame',
      'bridgeSessionId': sid,
      'seq': 2,
      'dataBase64': base64.encode(body),
    });
    expect(handled, isTrue);
    expect(events, [
      {'n': 42},
    ]);
  });

  test('tracks relay acknowledgements of outbound messages', () {
    bridge.acceptPayload({
      'zcode_type': 'rpc-frame-ack',
      'bridgeSessionId': sid,
      'bridgeGeneration': 1,
      'ackMessageSeq': 1,
    });
    expect(bridge.lastAckedMessageSeq, 1);

    // Future acks beyond what we sent are ignored (web degrades; we only
    // track the high-water mark here).
    bridge.acceptPayload({
      'zcode_type': 'rpc-frame-ack',
      'bridgeSessionId': sid,
      'bridgeGeneration': 1,
      'ackMessageSeq': 99,
    });
    expect(bridge.lastAckedMessageSeq, 1);
  });
}

List<Map<String, dynamic>> outboundFramesFrom(
  List<Map<String, dynamic>> sent,
) =>
    [
      for (final payload in sent)
        if (payload['zcode_type'] == 'rpc-frame') payload
    ];
