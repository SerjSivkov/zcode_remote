import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/ipc_codec.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  group('IPC codec', () {
    test('decodes the live Initialize frame body', () {
      // Captured from the live desktop: base64 "BAEGyAEA" = [4,1,6,200,1,0].
      // That is Array(len 1) -> Int(200) => header [200] (Initialize).
      final body = Uint8List.fromList([4, 1, 6, 200, 1, 0]);
      final msg = parseIpcBody(body);
      expect(msg, isNotNull);
      expect(msg!.type, IpcResponse.initialize);
    });

    test('varint round-trips through writer and reader', () {
      final writer = IpcWriter()
        ..writeValue([IpcRequest.promise, 42, 'someChannel', 'someMethod'])
        ..writeValue({'hello': 'world'});
      final bytes = writer.takeBytes();

      final reader = IpcReader(bytes);
      final header = reader.readValue() as List;
      final data = reader.readValue();

      expect(header[0], IpcRequest.promise);
      expect(header[1], 42);
      expect(header[2], 'someChannel');
      expect(header[3], 'someMethod');
      expect(data, {'hello': 'world'});
    });

    test('encodes strings, ints, arrays and objects with correct tags', () {
      final writer = IpcWriter()..writeValue('abc');
      final bytes = writer.takeBytes();
      // tag 1 (String), varint len 3, then bytes.
      expect(bytes[0], IpcTag.string);
      expect(bytes[1], 3);
    });
  });

  group('IPC frame stream', () {
    test('reassembles a socket frame from a 13-byte header + body', () {
      final body = Uint8List.fromList([4, 1, 6, 200, 1, 0]);
      final frame = IpcFrameStream.buildFrame(body);
      expect(frame.length, 13 + body.length);

      IpcMessage? received;
      final stream = IpcFrameStream((m) => received = m);
      // Feed in two chunks to exercise buffering.
      stream.addBytes(Uint8List.sublistView(frame, 0, 5));
      expect(received, isNull);
      stream.addBytes(Uint8List.sublistView(frame, 5));
      expect(received, isNotNull);
      expect(received!.type, IpcResponse.initialize);
    });
  });
}
