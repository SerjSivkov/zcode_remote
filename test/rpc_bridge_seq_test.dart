import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/ipc_codec.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  // Build an rpc-frame payload carrying an IPC EventFire (id, data) so we can
  // assert which frames get delivered vs dropped by the seq reassembler.
  String eventFrameB64(int listenerId, Object? data) {
    final body = (IpcWriter()
          ..writeValue([IpcResponse.eventFire, listenerId])
          ..writeValue(data))
        .takeBytes();
    return base64.encode(body);
  }

  Map<String, dynamic> frame(String sid, int seq, String b64) => {
        'zcode_type': 'rpc-frame',
        'bridgeSessionId': sid,
        'seq': seq,
        'dataBase64': b64,
      };

  late RpcBridge bridge;
  late List<Object?> events;
  late List<FrameGap> gaps;
  late String sid;
  const listenerId = 0;

  setUp(() {
    bridge = RpcBridge(workspaceKey: '/ws', sendPayload: (_) {});
    events = [];
    gaps = [];
    sid = bridge.bridgeSessionId;
    bridge.onGap.listen(gaps.add);
    // Register a listener id=0 so EventFire frames are dispatched.
    bridge.listen('zcode-session', 'onDynamicSessionEvent', events.add);
  });

  tearDown(() => bridge.dispose());

  test('delivers in-order frames and advances seq', () {
    bridge.acceptPayload(frame(sid, 1, eventFrameB64(listenerId, {'n': 1})));
    bridge.acceptPayload(frame(sid, 2, eventFrameB64(listenerId, {'n': 2})));
    expect(events, [
      {'n': 1},
      {'n': 2},
    ]);
    expect(gaps, isEmpty);
  });

  test('drops duplicate / replayed frames (seq <= lastSeq)', () {
    bridge.acceptPayload(frame(sid, 1, eventFrameB64(listenerId, {'n': 1})));
    bridge.acceptPayload(frame(sid, 1, eventFrameB64(listenerId, {'n': 1})));
    bridge.acceptPayload(frame(sid, 2, eventFrameB64(listenerId, {'n': 2})));
    expect(events, [
      {'n': 1},
      {'n': 2},
    ]);
    expect(gaps, isEmpty);
  });

  test('detects a gap, fires onGap, still delivers, and resyncs', () async {
    bridge.acceptPayload(frame(sid, 1, eventFrameB64(listenerId, {'n': 1})));
    // Skip seq 2, 3 -> jump to 4.
    bridge.acceptPayload(frame(sid, 4, eventFrameB64(listenerId, {'n': 4})));
    // Next in-order frame after the gap (seq 5) should NOT re-trigger a gap.
    bridge.acceptPayload(frame(sid, 5, eventFrameB64(listenerId, {'n': 5})));

    // onGap is a broadcast stream; let it deliver.
    await Future<void>.delayed(Duration.zero);

    expect(gaps, hasLength(1));
    expect(gaps.first.expected, 2);
    expect(gaps.first.received, 4);
    expect(gaps.first.missed, 2);
    // Frames 1, 4, 5 delivered (whole messages); no gap storm on 5.
    expect(events, [
      {'n': 1},
      {'n': 4},
      {'n': 5},
    ]);
  });

  test('ignores frames from a different bridge session', () {
    final handled =
        bridge.acceptPayload(frame('other_sid', 1, eventFrameB64(0, {})));
    expect(handled, isFalse);
    expect(events, isEmpty);
  });

  test('resyncFrom re-baselines seq after a recovery snapshot', () {
    bridge.acceptPayload(frame(sid, 1, eventFrameB64(listenerId, {'n': 1})));
    // Simulate: recovery snapshot arrived that reflects state up to seq 50.
    bridge.resyncFrom(50);
    // Older frames are now treated as duplicates.
    bridge.acceptPayload(frame(sid, 10, eventFrameB64(listenerId, {'n': 10})));
    // The next authoritative frame (51) delivers in order.
    bridge.acceptPayload(frame(sid, 51, eventFrameB64(listenerId, {'n': 51})));

    expect(events, [
      {'n': 1},
      {'n': 51},
    ]);
    expect(gaps, isEmpty);
  });
}
