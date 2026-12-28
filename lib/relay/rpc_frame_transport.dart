import 'dart:convert';
import 'dart:typed_data';

/// The relay `rpc-frame` wire transport (web v4 parity).
///
/// Since web remote v4 every IPC message body is wrapped in a **reliable
/// frame envelope** instead of a bare `{seq, dataBase64}` payload:
///
///  * one logical message → one or more physical frames
///    (`fragmentIndex` / `fragmentCount`) split to fit
///    [rpcMaxPhysicalFrameBytes];
///  * every frame carries a global physical `seq`, a logical `messageSeq`,
///    the total `messageBytes` and a CRC-32 `checksum` of the whole message;
///  * the receiver reassembles frames in order, verifies the checksum, then
///    acknowledges the logical message with `rpc-frame-ack`
///    (`ackMessageSeq`).
///
/// Reconstructed from the official web client bundle (`/remote/v4/4.2.1`):
/// constants `Wg`, identity schema `Jg`, frame schema `Zg`, ack schema `Qg`,
/// encoder `d_`, assembler `g_`, CRC-32 `_r` / `Bg`, canonical base64 `Xg`/`Hg`/`Ug`.

/// Largest safe JS integer (`2**53 - 1`); all seq / generation fields are
/// validated against it so Dart and the web client agree on valid envelopes.
const int rpcMaxSafeInt = 9007199254740991;

/// Physical frame envelope limit (web `Wg.maxPhysicalFrameBytes`).
const rpcMaxPhysicalFrameBytes = 1024 * 1024;

/// Logical message size limit (web `Wg.maxMessageBytes`).
const rpcMaxMessageBytes = 16 * 1024 * 1024;

/// Fragment count limit (web `Wg.maxFragments`).
const rpcMaxFragments = 64;

/// Inbound assembly timeout (web `Wg.assemblyTimeoutMs`).
const rpcAssemblyTimeoutMs = 30000;

/// Identity id length limit (web `Wg.transportIdMaxChars`).
const rpcTransportIdMaxChars = 256;

final _idPattern = RegExp(r'^[A-Za-z0-9._~-]+$');
final _checksumPattern = RegExp(r'^[0-9a-f]{8}$');

/// Thrown when a message cannot be encoded into a valid frame envelope.
class RpcFrameEncodingError implements Exception {
  RpcFrameEncodingError(this.reasonCode);

  final String reasonCode;

  @override
  String toString() => reasonCode;
}

/// Bridge identity echoed by the relay in `workspace-bridge-ready`.
///
/// Every `rpc-frame` / `rpc-frame-ack` in both directions must carry exactly
/// these fields (web `f_`/`p_` identity match).
class BridgeIdentity {
  const BridgeIdentity({
    required this.bridgeSessionId,
    this.bridgeGeneration,
    this.recoveryId,
  });

  final String bridgeSessionId;
  final int? bridgeGeneration;
  final String? recoveryId;

  bool get isValid {
    if (bridgeSessionId.isEmpty ||
        bridgeSessionId.length > rpcTransportIdMaxChars ||
        !_idPattern.hasMatch(bridgeSessionId)) {
      return false;
    }
    if (bridgeGeneration != null &&
        (bridgeGeneration! < 0 || bridgeGeneration! > rpcMaxSafeInt)) {
      return false;
    }
    final recovery = recoveryId;
    if (recovery != null &&
        (recovery.isEmpty ||
            recovery.length > rpcTransportIdMaxChars ||
            !_idPattern.hasMatch(recovery))) {
      return false;
    }
    return true;
  }

  Map<String, Object?> toEnvelope() => {
        'bridgeSessionId': bridgeSessionId,
        if (bridgeGeneration != null) 'bridgeGeneration': bridgeGeneration,
        if (recoveryId != null) 'recoveryId': recoveryId,
      };

  /// Exact field match against a payload (web `f_`: undefined === undefined).
  bool matchesPayload(Map<String, dynamic> payload) =>
      payload['bridgeSessionId'] == bridgeSessionId &&
      payload['bridgeGeneration'] == bridgeGeneration &&
      payload['recoveryId'] == recoveryId;

  /// True when the payload carries at least one identity key but not all of
  /// them match (web `p_`).
  bool isForeignPayload(Map<String, dynamic> payload) {
    final hasAny = payload.containsKey('bridgeSessionId') ||
        payload.containsKey('bridgeGeneration') ||
        payload.containsKey('recoveryId');
    return hasAny && !matchesPayload(payload);
  }
}

/// CRC-32 (ISO-HDLC, reflected 0xEDB88320) as a lowercase 8-char hex —
/// byte-for-byte the web client's `Bg`.
String rpcCrc32Hex(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc >>> 1) ^ ((crc & 1) != 0 ? 0xEDB88320 : 0);
    }
  }
  return ((crc ^ 0xFFFFFFFF) & 0xFFFFFFFF)
      .toRadixString(16)
      .padLeft(8, '0');
}

/// Envelope size in bytes as measured by the web client for capacity
/// accounting: `{type:'data', payload, client_ts, server_ts}` with both
/// timestamps at their worst case (`2**53-1`, web `n_`/`t_`).
int rpcEnvelopeBytes(Map<String, dynamic> payload) => utf8.encode(jsonEncode({
      'type': 'data',
      'payload': payload,
      'client_ts': rpcMaxSafeInt,
      'server_ts': rpcMaxSafeInt,
    })).length;

/// Strict canonical base64 check matching the web client's `Xg`:
/// min 4 chars, max [rpcMaxPhysicalFrameBytes], valid padding, no whitespace,
/// and re-encoding the decoded bytes yields the exact original string.
bool _isCanonicalBase64(String value) {
  if (value.length < 4 || value.length > rpcMaxPhysicalFrameBytes) {
    return false;
  }
  try {
    final decoded = base64.decode(value);
    return decoded.isNotEmpty && base64.encode(decoded) == value;
  } on FormatException {
    return false;
  }
}

Map<String, dynamic> _framePayload({
  required BridgeIdentity identity,
  required int seq,
  required int messageSeq,
  required int fragmentIndex,
  required int fragmentCount,
  required int messageBytes,
  required String checksum,
  required String dataBase64,
}) =>
    {
      'zcode_type': 'rpc-frame',
      ...identity.toEnvelope(),
      'seq': seq,
      'messageSeq': messageSeq,
      'fragmentIndex': fragmentIndex,
      'fragmentCount': fragmentCount,
      'messageBytes': messageBytes,
      'checksum': {'algorithm': 'crc32', 'value': checksum},
      'dataBase64': dataBase64,
    };

/// Maximum message bytes per fragment so the worst-case envelope still fits
/// into [rpcMaxPhysicalFrameBytes] (web `u_` binary search).
int _maxChunkBytes({
  required BridgeIdentity identity,
  required int endSeq,
  required int messageSeq,
  required int fragmentCount,
  required int messageBytes,
  required String checksum,
}) {
  final skeleton = rpcEnvelopeBytes(_framePayload(
    identity: identity,
    seq: endSeq,
    messageSeq: messageSeq,
    fragmentIndex: fragmentCount - 1,
    fragmentCount: fragmentCount,
    messageBytes: messageBytes,
    checksum: checksum,
    dataBase64: '',
  ));
  var low = 0;
  var high = messageBytes;
  while (low < high) {
    final mid = (low + high + 1) ~/ 2;
    final base64Chars = 4 * ((mid + 2) ~/ 3);
    if (skeleton + base64Chars <= rpcMaxPhysicalFrameBytes) {
      low = mid;
    } else {
      high = mid - 1;
    }
  }
  return low;
}

/// Encodes one IPC message body into physical `rpc-frame` payloads
/// (web `d_`).
List<Map<String, dynamic>> encodeRpcFrames(
  Uint8List message, {
  required BridgeIdentity identity,
  required int firstPhysicalSeq,
  required int messageSeq,
}) {
  if (!identity.isValid) {
    throw RpcFrameEncodingError('remote.rpcFrame.invalidIdentity');
  }
  if (firstPhysicalSeq <= 0 || firstPhysicalSeq > rpcMaxSafeInt) {
    throw RpcFrameEncodingError('remote.rpcFrame.invalidPhysicalSeq');
  }
  if (messageSeq <= 0 || messageSeq > rpcMaxSafeInt) {
    throw RpcFrameEncodingError('remote.rpcFrame.invalidMessageSeq');
  }
  if (message.isEmpty) {
    throw RpcFrameEncodingError('remote.rpcFrame.emptyMessage');
  }
  if (message.length > rpcMaxMessageBytes) {
    throw RpcFrameEncodingError('remote.rpcFrame.messageTooLarge');
  }

  final checksum = rpcCrc32Hex(message);
  var fragmentCount = 1;
  var chunkBytes = 0;
  for (;;) {
    final endSeq = firstPhysicalSeq + fragmentCount - 1;
    if (endSeq > rpcMaxSafeInt) {
      throw RpcFrameEncodingError('remote.rpcFrame.sequenceOverflow');
    }
    chunkBytes = _maxChunkBytes(
      identity: identity,
      endSeq: endSeq,
      messageSeq: messageSeq,
      fragmentCount: fragmentCount,
      messageBytes: message.length,
      checksum: checksum,
    );
    if (chunkBytes < 1) {
      throw RpcFrameEncodingError('remote.rpcFrame.envelopeTooLarge');
    }
    final needed = (message.length + chunkBytes - 1) ~/ chunkBytes;
    if (needed > rpcMaxFragments) {
      throw RpcFrameEncodingError('remote.rpcFrame.fragmentLimitExceeded');
    }
    if (needed <= fragmentCount) break;
    fragmentCount = needed;
  }

  final frames = <Map<String, dynamic>>[];
  for (var i = 0; i < fragmentCount; i++) {
    final start = i * chunkBytes;
    final end =
        start + chunkBytes > message.length ? message.length : start + chunkBytes;
    final chunk = message.sublist(start, end);
    final frame = _framePayload(
      identity: identity,
      seq: firstPhysicalSeq + i,
      messageSeq: messageSeq,
      fragmentIndex: i,
      fragmentCount: fragmentCount,
      messageBytes: message.length,
      checksum: checksum,
      dataBase64: base64.encode(chunk),
    );
    if (rpcEnvelopeBytes(frame) > rpcMaxPhysicalFrameBytes) {
      throw RpcFrameEncodingError('remote.rpcFrame.internalEnvelopeError');
    }
    frames.add(frame);
  }
  return frames;
}

/// Schema check for an inbound physical frame (web `Zg.safeParse`).
bool isValidRpcFrame(Map<String, dynamic> payload) {
  if (payload['zcode_type'] != 'rpc-frame') return false;
  final sessionId = payload['bridgeSessionId'];
  if (sessionId is! String ||
      sessionId.isEmpty ||
      sessionId.length > rpcTransportIdMaxChars ||
      !_idPattern.hasMatch(sessionId)) {
    return false;
  }
  if (!identityFieldValid(payload)) return false;

  final seq = payload['seq'];
  final messageSeq = payload['messageSeq'];
  final fragmentIndex = payload['fragmentIndex'];
  final fragmentCount = payload['fragmentCount'];
  final messageBytes = payload['messageBytes'];
  if (seq is! int || seq <= 0 || seq > rpcMaxSafeInt) return false;
  if (messageSeq is! int || messageSeq <= 0 || messageSeq > rpcMaxSafeInt) {
    return false;
  }
  if (fragmentIndex is! int || fragmentIndex < 0 || fragmentIndex >= rpcMaxFragments) {
    return false;
  }
  if (fragmentCount is! int || fragmentCount <= 0 || fragmentCount > rpcMaxFragments) {
    return false;
  }
  if (messageBytes is! int || messageBytes <= 0 || messageBytes > rpcMaxMessageBytes) {
    return false;
  }
  if (fragmentIndex >= fragmentCount) return false;
  if (fragmentCount > messageBytes) return false;

  final checksum = payload['checksum'];
  if (checksum is! Map) return false;
  final algorithm = checksum['algorithm'];
  final value = checksum['value'];
  if (algorithm != 'crc32' || value is! String || !_checksumPattern.hasMatch(value)) {
    return false;
  }

  final dataBase64 = payload['dataBase64'];
  if (dataBase64 is! String || !_isCanonicalBase64(dataBase64)) return false;
  if (rpcEnvelopeBytes(payload) > rpcMaxPhysicalFrameBytes) return false;
  return true;
}

/// Schema check for an inbound `rpc-frame-ack` (web `Qg`).
bool isValidRpcFrameAck(Map<String, dynamic> payload) {
  if (payload['zcode_type'] != 'rpc-frame-ack') return false;
  final sessionId = payload['bridgeSessionId'];
  if (sessionId is! String ||
      sessionId.isEmpty ||
      sessionId.length > rpcTransportIdMaxChars ||
      !_idPattern.hasMatch(sessionId)) {
    return false;
  }
  if (!identityFieldValid(payload)) return false;
  final ack = payload['ackMessageSeq'];
  return ack is int && ack > 0 && ack <= rpcMaxSafeInt;
}

bool identityFieldValid(Map<String, dynamic> payload) {
  final generation = payload['bridgeGeneration'];
  if (generation != null &&
      (generation is! int || generation < 0 || generation > rpcMaxSafeInt)) {
    return false;
  }
  final recovery = payload['recoveryId'];
  if (recovery != null &&
      (recovery is! String ||
          recovery.isEmpty ||
          recovery.length > rpcTransportIdMaxChars ||
          !_idPattern.hasMatch(recovery))) {
    return false;
  }
  return true;
}

/// Outcome of feeding one inbound payload to [RpcFrameAssembler].
sealed class RpcFrameResult {
  const RpcFrameResult();
}

/// The logical message was fully assembled and checksum-verified.
class RpcFrameComplete extends RpcFrameResult {
  const RpcFrameComplete({required this.messageSeq, required this.bytes});

  final int messageSeq;
  final Uint8List bytes;
}

/// Replay of an already-delivered frame/message; [ackMessageSeq] should be
/// re-acknowledged (web `duplicate`).
class RpcFrameDuplicate extends RpcFrameResult {
  const RpcFrameDuplicate({this.ackMessageSeq});

  final int? ackMessageSeq;
}

/// The frame advanced the message but more fragments are pending.
class RpcFrameIncomplete extends RpcFrameResult {
  const RpcFrameIncomplete({required this.messageSeq});

  final int messageSeq;
}

/// Terminal (or dropped) protocol violation. Non-terminal faults — identity
/// mismatches and assembly timeouts — are dropped without degrading; terminal
/// ones poison the bridge (web `enterDegraded`).
class RpcFrameFault extends RpcFrameResult {
  const RpcFrameFault({required this.reason, required this.terminal});

  final String reason;
  final bool terminal;
}

/// Reassembles inbound physical frames into logical IPC message bodies
/// (web `g_`).
class RpcFrameAssembler {
  RpcFrameAssembler({required this.identity});

  final BridgeIdentity identity;

  int expectedPhysicalSeq = 1;
  int expectedMessageSeq = 1;
  int lastCompletedMessageSeq = 0;
  bool physicalSequenceExhausted = false;
  bool messageSequenceExhausted = false;

  _ActiveAssembly? _active;
  Map<int, String> _settledFingerprints = const {};

  /// Current assembly progress, for diagnostics.
  int? get activeMessageSeq => _active?.messageSeq;

  RpcFrameFault _fault(String reason, {required bool terminal}) =>
      RpcFrameFault(reason: reason, terminal: terminal);

  /// Web assembly timeout is driven by a timer; we check lazily on accept
  /// (the relay streams continuously, so a stalled assembly is detected on
  /// the next frame anyway).
  RpcFrameFault? _expire(DateTime now) {
    final active = _active;
    if (active == null) return null;
    final elapsed = now.difference(active.firstSeenAt).inMilliseconds;
    if (elapsed < rpcAssemblyTimeoutMs) return null;
    _active = null;
    return _fault('remote.rpcFrame.assemblyTimeout', terminal: true);
  }

  /// Feeds one validated-shape payload; [now] is injectable for tests.
  RpcFrameResult accept(Map<String, dynamic> payload, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    if (identity.isForeignPayload(payload)) {
      return _fault('remote.rpcFrame.identityMismatch', terminal: false);
    }
    final expired = _expire(ts);
    if (expired != null) return expired;

    final rawBase64 = payload['dataBase64'];
    if (rawBase64 is! String ||
        rawBase64.length > rpcMaxPhysicalFrameBytes ||
        !_isCanonicalBase64(rawBase64)) {
      return _fault('remote.rpcFrame.invalidBase64', terminal: true);
    }
    if (!isValidRpcFrame(payload)) {
      return _fault('remote.rpcFrame.invalidMetadata', terminal: true);
    }
    if (rpcEnvelopeBytes(payload) > rpcMaxPhysicalFrameBytes) {
      return _fault('remote.rpcFrame.envelopeTooLarge', terminal: true);
    }
    if (!identity.matchesPayload(payload)) {
      return _fault('remote.rpcFrame.identityMismatch', terminal: false);
    }

    final seq = payload['seq'] as int;
    final messageSeq = payload['messageSeq'] as int;
    final fragmentIndex = payload['fragmentIndex'] as int;
    final fragmentCount = payload['fragmentCount'] as int;
    final messageBytes = payload['messageBytes'] as int;
    final checksum =
        (payload['checksum'] as Map)['value']! as String;
    final chunk = base64.decode(payload['dataBase64'] as String);
    if (chunk.isEmpty) {
      return _fault('remote.rpcFrame.invalidBase64', terminal: true);
    }

    final fingerprint = _fingerprint(
      messageSeq: messageSeq,
      fragmentIndex: fragmentIndex,
      fragmentCount: fragmentCount,
      messageBytes: messageBytes,
      checksum: checksum,
      chunk: chunk,
    );

    final activeFp = _active?.fingerprints[seq];
    if (activeFp != null) {
      return activeFp == fingerprint
          ? RpcFrameDuplicate(ackMessageSeq: _dupAck())
          : _fault('remote.rpcFrame.conflictingDuplicate', terminal: true);
    }
    final settledFp = _settledFingerprints[seq];
    if (settledFp != null) {
      if (settledFp == fingerprint) {
        return RpcFrameDuplicate(ackMessageSeq: _dupAck());
      }
      if (physicalSequenceExhausted && messageSeq != _settledMessageSeq) {
        return _fault('remote.rpcFrame.physicalSequenceExhausted',
            terminal: true);
      }
      return _fault('remote.rpcFrame.conflictingDuplicate', terminal: true);
    }
    if (seq < expectedPhysicalSeq) {
      return RpcFrameDuplicate(ackMessageSeq: _dupAck());
    }
    if (physicalSequenceExhausted) {
      return _fault('remote.rpcFrame.physicalSequenceExhausted',
          terminal: true);
    }
    if (messageSequenceExhausted && _active == null) {
      return _fault('remote.rpcFrame.messageSequenceExhausted',
          terminal: true);
    }
    if (seq > expectedPhysicalSeq) {
      return _fault('remote.rpcFrame.physicalGap', terminal: true);
    }
    if (messageSeq != expectedMessageSeq) {
      return _fault('remote.rpcFrame.messageGap', terminal: true);
    }

    final active = _active;
    final staged = active?.fragments.length ?? 0;
    if (fragmentIndex != staged) {
      return _fault('remote.rpcFrame.fragmentGap', terminal: true);
    }
    if (active != null &&
        (fragmentCount != active.fragmentCount ||
            messageBytes != active.messageBytes)) {
      return _fault('remote.rpcFrame.metadataMismatch', terminal: true);
    }
    if (active != null && checksum != active.checksum) {
      return _fault('remote.rpcFrame.checksumMismatch', terminal: true);
    }

    final assembly = _active ??= _ActiveAssembly(
      messageSeq: messageSeq,
      fragmentCount: fragmentCount,
      messageBytes: messageBytes,
      checksum: checksum,
      firstSeenAt: ts,
    );
    if (assembly.stagedBytes + chunk.length > assembly.messageBytes) {
      _active = null;
      return _fault('remote.rpcFrame.lengthMismatch', terminal: true);
    }
    assembly.fragments.add(chunk);
    assembly.fingerprints[seq] = fingerprint;
    assembly.stagedBytes += chunk.length;
    if (seq == 9007199254740991) {
      physicalSequenceExhausted = true;
    } else {
      expectedPhysicalSeq += 1;
    }
    if (assembly.fragments.length < assembly.fragmentCount) {
      return RpcFrameIncomplete(messageSeq: messageSeq);
    }
    if (assembly.stagedBytes != assembly.messageBytes) {
      _active = null;
      return _fault('remote.rpcFrame.lengthMismatch', terminal: true);
    }
    final bytes = Uint8List(assembly.messageBytes);
    var offset = 0;
    for (final fragment in assembly.fragments) {
      bytes.setAll(offset, fragment);
      offset += fragment.length;
    }
    if (rpcCrc32Hex(bytes) != assembly.checksum) {
      _active = null;
      return _fault('remote.rpcFrame.checksumMismatch', terminal: true);
    }

    _settledFingerprints = Map<int, String>.of(assembly.fingerprints);
    _settledMessageSeq = assembly.messageSeq;
    _active = null;
    lastCompletedMessageSeq = assembly.messageSeq;
    if (assembly.messageSeq == 9007199254740991) {
      messageSequenceExhausted = true;
    } else {
      expectedMessageSeq += 1;
    }
    return RpcFrameComplete(messageSeq: assembly.messageSeq, bytes: bytes);
  }

  int? _settledMessageSeq;

  int? _dupAck() => lastCompletedMessageSeq > 0 ? lastCompletedMessageSeq : null;

  String _fingerprint({
    required int messageSeq,
    required int fragmentIndex,
    required int fragmentCount,
    required int messageBytes,
    required String checksum,
    required List<int> chunk,
  }) =>
      '$messageSeq|$fragmentIndex|$fragmentCount|$messageBytes|$checksum|'
      '${rpcCrc32Hex(chunk)}';
}

class _ActiveAssembly {
  _ActiveAssembly({
    required this.messageSeq,
    required this.fragmentCount,
    required this.messageBytes,
    required this.checksum,
    required this.firstSeenAt,
  });

  final int messageSeq;
  final int fragmentCount;
  final int messageBytes;
  final String checksum;
  final DateTime firstSeenAt;
  final List<Uint8List> fragments = [];
  final Map<int, String> fingerprints = {};
  int stagedBytes = 0;
}
