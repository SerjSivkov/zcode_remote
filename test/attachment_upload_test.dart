import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/attachment_upload.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  test('checksum returns sha256:<hex>', () {
    final sum = AttachmentUploadService.checksum(utf8.encode('hello'));
    expect(
      sum,
      'sha256:2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
    );
  });

  test('uploads in chunks and commits to an attachment ref', () async {
    final calls = <String>[];
    final service = AttachmentUploadService(
      bridge: _Bridge(calls),
      workspacePath: '/ws',
      sessionId: 'sess_1',
      chunkBytes: 4,
    );
    final progress = <int>[];
    final ref = await service.upload(
      bytes: Uint8List.fromList(utf8.encode('abcdefghij')),
      fileName: 'notes.txt',
      mime: 'text/plain',
      onProgress: (uploaded, total) => progress.add(uploaded),
    );
    expect(ref.ref, 'att_1');
    expect(calls, ['attachmentBeginV4', 'attachmentChunkV4', 'attachmentChunkV4', 'attachmentChunkV4', 'attachmentCommitV4']);
    expect(progress.last, 10);
  });

  test('aborts upload on chunk failure', () async {
    final calls = <String>[];
    final service = AttachmentUploadService(
      bridge: _Bridge(calls, failChunk: true),
      workspacePath: '/ws',
      sessionId: 'sess_1',
      chunkBytes: 4,
    );
    await expectLater(
      service.upload(
        bytes: Uint8List.fromList(utf8.encode('abcdefgh')),
        fileName: 'notes.txt',
      ),
      throwsA(isA<StateError>()),
    );
    expect(calls.last, 'attachmentAbortV4');
  });

  test('rejects empty and oversized files', () async {
    final service = AttachmentUploadService(
      bridge: _Bridge([]),
      workspacePath: '/ws',
      maxBytes: 8,
    );
    await expectLater(
      service.upload(bytes: Uint8List(0), fileName: 'a'),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      service.upload(bytes: Uint8List(9), fileName: 'a'),
      throwsA(isA<StateError>()),
    );
  });
}

class _Bridge extends RpcBridge {
  _Bridge(this.calls, {this.failChunk = false})
      : super(
          workspaceKey: '/ws',
          openBridgeGeneration: 1,
          sendPayload: (_) {},
        );

  final List<String> calls;
  final bool failChunk;
  int _chunk = 0;

  @override
  Future<Object?> call(String channel, String method, [Object? arg]) async {
    calls.add(method);
    switch (method) {
      case 'attachmentBeginV4':
        return {'state': 'beginning', 'nextChunkIndex': 0};
      case 'attachmentChunkV4':
        if (failChunk) return {'nextChunkIndex': -1};
        _chunk += 1;
        return {'nextChunkIndex': _chunk};
      case 'attachmentCommitV4':
        return {'ref': 'att_1'};
      default:
        return {};
    }
  }
}
