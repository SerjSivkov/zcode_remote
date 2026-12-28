import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/rpc_frame_transport.dart';

void main() {
  const identity = BridgeIdentity(
    bridgeSessionId: 'br_test',
    bridgeGeneration: 7,
    recoveryId: 'r-1',
  );

  Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));

  List<Map<String, dynamic>> encode(
    String text, {
    int firstSeq = 1,
    int messageSeq = 1,
    BridgeIdentity id = identity,
  }) =>
      encodeRpcFrames(
        bytes(text),
        identity: id,
        firstPhysicalSeq: firstSeq,
        messageSeq: messageSeq,
      );

  group('rpcCrc32Hex', () {
    test('matches the standard CRC-32 check value', () {
      expect(rpcCrc32Hex(utf8.encode('123456789')), 'cbf43926');
      expect(rpcCrc32Hex(utf8.encode('')), '00000000');
    });
  });

  group('encodeRpcFrames', () {
    test('single-frame envelope carries the v4 fields', () {
      final frames = encode('hello');
      expect(frames, hasLength(1));
      final frame = frames.single;
      expect(frame['zcode_type'], 'rpc-frame');
      expect(frame['bridgeSessionId'], 'br_test');
      expect(frame['bridgeGeneration'], 7);
      expect(frame['recoveryId'], 'r-1');
      expect(frame['seq'], 1);
      expect(frame['messageSeq'], 1);
      expect(frame['fragmentIndex'], 0);
      expect(frame['fragmentCount'], 1);
      expect(frame['messageBytes'], 5);
      expect((frame['checksum'] as Map)['algorithm'], 'crc32');
      expect((frame['checksum'] as Map)['value'], rpcCrc32Hex(utf8.encode('hello')));
      expect(base64.decode(frame['dataBase64'] as String), utf8.encode('hello'));
      expect(rpcEnvelopeBytes(frame), lessThanOrEqualTo(rpcMaxPhysicalFrameBytes));
      expect(isValidRpcFrame(frame), isTrue);
    });

    test('continues the physical seq across messages', () {
      final first = encode('one', firstSeq: 5, messageSeq: 3);
      expect(first.single['seq'], 5);
      expect(first.single['messageSeq'], 3);
      final second = encode('two', firstSeq: 6, messageSeq: 4);
      expect(second.single['seq'], 6);
      expect(second.single['messageSeq'], 4);
    });

    test('splits a large message into ordered fragments', () {
      // Fragmentation only kicks in when the envelope would exceed 1 MiB.
      final payload = List<int>.generate(
        rpcMaxPhysicalFrameBytes + 65536,
        (i) => i % 251,
      );
      final frames = encodeRpcFrames(
        Uint8List.fromList(payload),
        identity: identity,
        firstPhysicalSeq: 10,
        messageSeq: 2,
      );
      expect(frames.length, greaterThan(1));
      expect(frames.length, lessThanOrEqualTo(rpcMaxFragments));

      final joined = <int>[];
      for (var i = 0; i < frames.length; i++) {
        final frame = frames[i];
        expect(frame['seq'], 10 + i);
        expect(frame['messageSeq'], 2);
        expect(frame['fragmentIndex'], i);
        expect(frame['fragmentCount'], frames.length);
        expect(frame['messageBytes'], payload.length);
        expect(rpcEnvelopeBytes(frame),
            lessThanOrEqualTo(rpcMaxPhysicalFrameBytes));
        expect(isValidRpcFrame(frame), isTrue);
        joined.addAll(base64.decode(frame['dataBase64'] as String));
      }
      expect(joined, payload);
    });

    test('rejects an empty message', () {
      expect(
        () => encodeRpcFrames(
          Uint8List(0),
          identity: identity,
          firstPhysicalSeq: 1,
          messageSeq: 1,
        ),
        throwsA(isA<RpcFrameEncodingError>()),
      );
    });
  });

  group('RpcFrameAssembler', () {
    RpcFrameAssembler newAssembler() =>
        RpcFrameAssembler(identity: identity);

    test('assembles a complete single-frame message', () {
      final assembler = newAssembler();
      final frame = encode('hello').single;
      final result = assembler.accept(frame);
      expect(result, isA<RpcFrameComplete>());
      final complete = result as RpcFrameComplete;
      expect(complete.messageSeq, 1);
      expect(utf8.decode(complete.bytes), 'hello');
      expect(assembler.lastCompletedMessageSeq, 1);
      expect(assembler.expectedMessageSeq, 2);
    });

    test('assembles multi-fragment messages in order', () {
      final assembler = newAssembler();
      final payload = String.fromCharCodes(
        List<int>.generate(rpcMaxPhysicalFrameBytes + 65536, (i) => 32 + i % 90),
      );
      final frames = encode(payload);
      expect(frames.length, greaterThan(1));

      RpcFrameResult? last;
      for (final frame in frames) {
        last = assembler.accept(frame);
      }
      expect(last, isA<RpcFrameComplete>());
      expect(utf8.decode((last as RpcFrameComplete).bytes), payload);
    });

    test('drops replays of a completed message and re-acks', () {
      final assembler = newAssembler();
      final frame = encode('hello').single;
      expect(assembler.accept(frame), isA<RpcFrameComplete>());

      final replay = assembler.accept(frame);
      expect(replay, isA<RpcFrameDuplicate>());
      expect((replay as RpcFrameDuplicate).ackMessageSeq, 1);
    });

    test('a replay of an older completed message re-acks the latest', () {
      final assembler = newAssembler();
      assembler.accept(encode('one').single);
      assembler.accept(encode('two', firstSeq: 2, messageSeq: 2).single);

      final replay = assembler.accept(encode('one').single);
      expect(replay, isA<RpcFrameDuplicate>());
      expect((replay as RpcFrameDuplicate).ackMessageSeq, 2);
    });

    test('rejects a physical gap as a terminal fault', () {
      final assembler = newAssembler();
      assembler.accept(encode('one').single);
      // seq jumps 1 -> 3.
      final result = assembler.accept(encode('three', firstSeq: 3, messageSeq: 3).single);
      expect(result, isA<RpcFrameFault>());
      final fault = result as RpcFrameFault;
      expect(fault.reason, 'remote.rpcFrame.physicalGap');
      expect(fault.terminal, isTrue);
    });

    test('rejects a messageSeq gap as a terminal fault', () {
      final assembler = newAssembler();
      final result =
          assembler.accept(encode('x', firstSeq: 1, messageSeq: 5).single);
      expect(result, isA<RpcFrameFault>());
      expect((result as RpcFrameFault).reason, 'remote.rpcFrame.messageGap');
    });

    test('drops frames with a foreign identity without degrading', () {
      final assembler = newAssembler();
      final foreign = encode(
        'hello',
        id: const BridgeIdentity(
          bridgeSessionId: 'br_other',
          bridgeGeneration: 1,
        ),
      ).single;
      final result = assembler.accept(foreign);
      expect(result, isA<RpcFrameFault>());
      final fault = result as RpcFrameFault;
      expect(fault.reason, 'remote.rpcFrame.identityMismatch');
      expect(fault.terminal, isFalse);
    });

    test('rejects a corrupted payload as invalid metadata', () {
      final assembler = newAssembler();
      final frame = Map<String, dynamic>.from(encode('hello').single)
        ..['messageBytes'] = 'nope';
      final result = assembler.accept(frame);
      expect(result, isA<RpcFrameFault>());
      expect((result as RpcFrameFault).reason, 'remote.rpcFrame.invalidMetadata');
      expect(result.terminal, isTrue);
    });

    test('faults on a checksum mismatch when reassembling', () {
      final assembler = newAssembler();
      final payload = String.fromCharCodes(
        List<int>.generate(rpcMaxPhysicalFrameBytes + 65536, (i) => 32 + i % 90),
      );
      final frames = encode(payload);
      final tampered = Map<String, dynamic>.from(frames.first)
        ..['checksum'] = {'algorithm': 'crc32', 'value': 'deadbeef'};
      assembler.accept(tampered);
      final result = assembler.accept(frames[1]);
      expect(result, isA<RpcFrameFault>());
      expect((result as RpcFrameFault).reason, 'remote.rpcFrame.checksumMismatch');
    });
  });

  group('validators', () {
    test('isValidRpcFrame rejects legacy bare frames', () {
      expect(
        isValidRpcFrame({
          'zcode_type': 'rpc-frame',
          'bridgeSessionId': 'br_test',
          'seq': 1,
          'dataBase64': base64.encode(utf8.encode('x')),
        }),
        isFalse,
      );
    });

    test('isValidRpcFrameAck checks the ack envelope', () {
      expect(
        isValidRpcFrameAck({
          'zcode_type': 'rpc-frame-ack',
          'bridgeSessionId': 'br_test',
          'bridgeGeneration': 7,
          'recoveryId': 'r-1',
          'ackMessageSeq': 3,
        }),
        isTrue,
      );
      expect(
        isValidRpcFrameAck({
          'zcode_type': 'rpc-frame-ack',
          'bridgeSessionId': 'br_test',
          'ackMessageSeq': 0,
        }),
        isFalse,
      );
    });

    test('BridgeIdentity matches payloads like the web client', () {
      expect(identity.matchesPayload({
        'bridgeSessionId': 'br_test',
        'bridgeGeneration': 7,
        'recoveryId': 'r-1',
      }), isTrue);
      expect(identity.matchesPayload({'bridgeSessionId': 'br_test'}), isFalse);
      expect(
        identity.isForeignPayload({'bridgeSessionId': 'br_other'}),
        isTrue,
      );
      // No identity keys at all → not foreign (web `p_`).
      expect(identity.isForeignPayload({'seq': 1}), isFalse);
    });

    test('rejects non-canonical base64 and out-of-range seq/generation', () {
      final frame = encode('hello').single;
      // "aGVsbG8=" has 4 unused low bits in the last sextet: "aGVsbG9=" decodes
      // to the same bytes but is not canonical.
      final nonCanonical = Map<String, dynamic>.from(frame)
        ..['dataBase64'] = 'aGVsbG9=';
      expect(isValidRpcFrame(nonCanonical), isFalse);
      expect(
        const BridgeIdentity(
          bridgeSessionId: 'br_test',
          bridgeGeneration: rpcMaxSafeInt + 1,
        ).isValid,
        isFalse,
      );
      expect(
        isValidRpcFrameAck({
          'zcode_type': 'rpc-frame-ack',
          'bridgeSessionId': 'br_test',
          'ackMessageSeq': rpcMaxSafeInt + 1,
        }),
        isFalse,
      );
    });

    test('encoder rejects physical sequence overflow on multi-fragment messages', () {
      final payload = Uint8List.fromList(
        List<int>.generate(rpcMaxPhysicalFrameBytes + 65536, (i) => i % 251),
      );
      expect(
        () => encodeRpcFrames(
          payload,
          identity: identity,
          firstPhysicalSeq: rpcMaxSafeInt,
          messageSeq: 1,
        ),
        throwsA(isA<RpcFrameEncodingError>()),
      );
    });
  });
}
