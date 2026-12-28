import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/ipc_codec.dart';

void main() {
  group('IPC codec', () {
    test('decodes the live Initialize frame body', () {
      // Captured from the live relay: base64 "BAEGyAEA" = [4,1,6,200,1,0].
      // Over the relay bridge, rpc-frame.dataBase64 is the raw IPC body:
      // Array(len 1) -> Int(200) => header [200] (Initialize).
      final body = Uint8List.fromList([4, 1, 6, 200, 1, 0]);
      final msg = parseIpcBody(body);
      expect(msg, isNotNull);
      expect(msg!.type, IpcResponse.initialize);
    });

    test('decodes a live PromiseSuccess header', () {
      // From live "BAIGyQEG…": Array(len 2) -> Int(201), Int(53).
      // 201 is a two-byte varint [0xC9, 0x01]; 53 is one byte.
      // => header [201, 53] (PromiseSuccess for request id 53).
      final body = Uint8List.fromList([4, 2, 6, 0xC9, 0x01, 6, 53]);
      final msg = parseIpcBody(body);
      expect(msg, isNotNull);
      expect(msg!.type, IpcResponse.promiseSuccess);
      expect(msg.id, 53);
    });

    test('varint round-trips through writer and reader', () {
      final writer = IpcWriter()
        ..writeValue([IpcRequest.eventListen, 42, 'zcode-session',
            'onDynamicSessionEvent'])
        ..writeValue(ipcEncodeListenArg(
            {'sessionId': 'sess_x', 'includeSnapshot': true}));
      final bytes = writer.takeBytes();

      final reader = IpcReader(bytes);
      final header = reader.readValue() as List;
      final data = reader.readValue();

      expect(header[0], IpcRequest.eventListen);
      expect(header[1], 42);
      expect(header[2], 'zcode-session');
      expect(header[3], 'onDynamicSessionEvent');
      expect(data, {'sessionId': 'sess_x', 'includeSnapshot': true});
    });

    test('ipcEncodeCallArgs wraps object params for channel calls', () {
      expect(ipcEncodeCallArgs(null), isEmpty);
      expect(
        ipcEncodeCallArgs({'workspacePath': '/proj'}),
        [
          {'workspacePath': '/proj'},
        ],
      );
    });

    test('ipcEncodeListenArg passes subscription objects directly', () {
      expect(ipcEncodeListenArg(null), isNull);
      expect(
        ipcEncodeListenArg({'sessionId': 'sess_x'}),
        {'sessionId': 'sess_x'},
      );
    });

    test('asStringKeyedMap coerces generic maps', () {
      final map = <dynamic, dynamic>{'type': 'snapshot', 1: 'x'};
      expect(asStringKeyedMap(map)?['type'], 'snapshot');
      expect(asStringKeyedMap(map)?['1'], 'x');
    });

    test('formatIpcError extracts message field from objects', () {
      expect(
        formatIpcError({'message': 'Session is not active'}),
        'Session is not active',
      );
    });

    test('isSessionInactiveIpcError detects inactive session failures', () {
      expect(
        isSessionInactiveIpcError(
          Exception('Session is not active: abc'),
        ),
        isTrue,
      );
      expect(
        isSessionInactiveIpcError(Exception('network timeout')),
        isFalse,
      );
    });

    test('encodes strings with the correct tag and length', () {
      final bytes = (IpcWriter()..writeValue('abc')).takeBytes();
      expect(bytes[0], IpcTag.string);
      expect(bytes[1], 3);
    });

    test('encodes a large varint length across multiple bytes', () {
      // 200 needs two 7-bit groups: 200 = 0xC8 -> [0xC8, 0x01].
      final bytes = (IpcWriter()..writeValue(200)).takeBytes();
      expect(bytes[0], IpcTag.int_);
      expect(bytes[1], 0xC8);
      expect(bytes[2], 0x01);
    });
  });
  test('decodes nested Uint8Array marker in object tag', () {
    final value = {
      'kind': 'attachment',
      'bytes': {'__zcode_rpc_nested_uint8array_v1': base64.encode([1, 2, 3])},
    };
    final bytes = (IpcWriter()..writeValue(value)).takeBytes();
    final decoded = IpcReader(bytes).readValue() as Map;
    expect(decoded['bytes'], [1, 2, 3]);
  });

  test('rejects truncated and overflowing varints', () {
    expect(() => IpcReader(Uint8List.fromList([IpcTag.string, 0x80])).readValue(),
        throwsA(isA<FormatException>()));
    expect(() => IpcReader(Uint8List.fromList([IpcTag.int_, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x02])).readValue(),
        throwsA(isA<FormatException>()));
    expect(() => IpcReader(Uint8List.fromList([IpcTag.string, 0x08, 0x61])).readValue(),
        throwsA(isA<FormatException>()));
    expect(() => IpcWriter()..writeValue(-1), throwsA(isA<ArgumentError>()));
  });

  test('formatIpcError handles structured promiseErrorObj', () {
    expect(formatIpcError({'name': 'Error', 'detail': 'boom'}), 'Error: boom');
    expect(formatIpcError({'error': {'message': 'inner'}}), 'inner');
  });
}
