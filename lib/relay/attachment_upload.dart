import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'ipc_codec.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';

/// Chunk size for V4 attachment uploads (web `bp`).
const int attachmentChunkBytes = 384 * 1024;

/// Maximum attachment size (web `ig.attachmentMaxBytes`).
const int attachmentMaxBytes = 20 * 1024 * 1024;

/// Result of a V4 attachment upload (web `attachmentCommitV4`).
class AttachmentRef {
  const AttachmentRef({required this.ref, this.fileName, this.mime});

  final String ref;
  final String? fileName;
  final String? mime;

  static AttachmentRef? fromJson(Object? raw) {
    final map = asStringKeyedMap(raw);
    final ref = map?['ref']?.toString();
    if (ref == null || ref.isEmpty) return null;
    return AttachmentRef(
      ref: ref,
      fileName: map?['fileName']?.toString(),
      mime: map?['mime']?.toString(),
    );
  }
}

/// Uploads files to the desktop over V4 `attachmentBeginV4` /
/// `attachmentChunkV4` / `attachmentCommitV4` / `attachmentAbortV4`
/// (web `rhe`).
///
/// Files are split into 384 KiB chunks with a SHA-256 checksum of the whole
/// payload. On error the upload transaction is aborted so the desktop does
/// not retain staged chunks.
class AttachmentUploadService {
  AttachmentUploadService({
    required this.bridge,
    required this.workspacePath,
    this.workspaceIdentity,
    this.sessionId,
    this.chunkBytes = attachmentChunkBytes,
    this.maxBytes = attachmentMaxBytes,
  });

  final RpcBridge bridge;
  final String workspacePath;
  final String? workspaceIdentity;
  final String? sessionId;
  final int chunkBytes;
  final int maxBytes;

  Map<String, dynamic> _scope() => {
        'workspacePath': workspacePath,
        if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
          'workspaceIdentity': workspaceIdentity!.trim(),
        'sessionId': sessionId,
      };

  Future<Object?> _call(String method, Map<String, dynamic> arg) =>
      bridge.call(RpcChannels.agent, method, {..._scope(), ...arg});

  /// Computes `sha256:<hex>` of the file (web `ehe`).
  static String checksum(Uint8List bytes) =>
      'sha256:${sha256.convert(bytes).toString()}';

  /// Uploads [bytes] and returns the committed [AttachmentRef].
  Future<AttachmentRef> upload({
    required Uint8List bytes,
    required String fileName,
    String mime = 'application/octet-stream',
    String? uploadId,
    void Function(int uploaded, int total)? onProgress,
  }) async {
    if (bytes.isEmpty) throw StateError('Attachment is empty');
    if (bytes.length > maxBytes) {
      throw StateError('Attachment exceeds ${maxBytes ~/ (1024 * 1024)} MiB');
    }
    final id = uploadId ??
        'upload-${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';
    final totalChunks = (bytes.length + chunkBytes - 1) ~/ chunkBytes;
    final base = {
      'uploadId': id,
      'sessionId': sessionId,
      'fileName': fileName,
      'mime': mime,
      'totalBytes': bytes.length,
      'totalChunks': totalChunks,
    };

    final beginResult = await _call('attachmentBeginV4', {
      ...base,
      'checksum': checksum(bytes),
    });
    final begun = asStringKeyedMap(beginResult);
    if (begun?['state'] == 'committed') {
      final ref = AttachmentRef.fromJson(begun);
      if (ref != null) return ref;
    }
    final nextIndex = begun?['nextChunkIndex'] is int
        ? begun!['nextChunkIndex']! as int
        : 0;
    if (nextIndex > totalChunks) {
      throw StateError('fault.attachment.invalidServerProgress');
    }
    onProgress?.call(nextIndex * chunkBytes > bytes.length
        ? bytes.length
        : nextIndex * chunkBytes, bytes.length);

    try {
      for (var i = nextIndex; i < totalChunks; i++) {
        final start = i * chunkBytes;
        final end = start + chunkBytes > bytes.length
            ? bytes.length
            : start + chunkBytes;
        final chunk = bytes.sublist(start, end);
        final chunkResult = await _call('attachmentChunkV4', {
          'uploadId': id,
          'sessionId': sessionId,
          'chunkIndex': i,
          'dataBase64': base64.encode(chunk),
        });
        final ack = asStringKeyedMap(chunkResult);
        if (ack?['nextChunkIndex'] != i + 1) {
          throw StateError('fault.attachment.invalidServerProgress');
        }
        onProgress?.call(end, bytes.length);
      }
      final commitResult = await _call('attachmentCommitV4', base);
      final ref = AttachmentRef.fromJson(commitResult);
      if (ref == null) throw StateError('Attachment commit did not return ref');
      return ref;
    } catch (e) {
      try {
        await _call('attachmentAbortV4', {
          'uploadId': id,
          'sessionId': sessionId,
        });
      } catch (_) {
        // Ignore abort failure; surface the original upload error.
      }
      rethrow;
    }
  }
}
