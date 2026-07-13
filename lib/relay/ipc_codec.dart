import 'dart:convert';
import 'dart:typed_data';

/// VS Code IPC value type tags (from the desktop's serializer).
class IpcTag {
  static const undefined = 0;
  static const string = 1;
  static const buffer = 2;
  static const vsBuffer = 3;
  static const array = 4;
  static const object = 5;
  static const int_ = 6;
}

/// Response message types the desktop's ChannelServer sends.
class IpcResponse {
  static const initialize = 200;
  static const promiseSuccess = 201;
  static const promiseError = 202;
  static const promiseErrorObj = 203;
  static const eventFire = 204;
}

/// Request message types the client sends.
class IpcRequest {
  static const promise = 100;
  static const promiseCancel = 101;
  static const eventListen = 102;
  static const eventDispose = 103;
}

/// Reads VS Code IPC values (tag + 7-bit varint length) from a byte buffer.
///
/// Verified against a live desktop frame: `BAEGyAEA` decodes to `[200]`
/// (an `Initialize` message).
class IpcReader {
  IpcReader(this._bytes);

  final Uint8List _bytes;
  int _pos = 0;

  bool get hasMore => _pos < _bytes.length;

  int _readVarint() {
    var value = 0;
    var shift = 0;
    while (true) {
      final b = _bytes[_pos++];
      value |= (b & 0x7f) << shift;
      if ((b & 0x80) == 0) break;
      shift += 7;
    }
    return value;
  }

  /// Reads a single serialized value.
  Object? readValue() {
    final tag = _bytes[_pos++];
    switch (tag) {
      case IpcTag.undefined:
        return null;
      case IpcTag.string:
        final n = _readVarint();
        final s = utf8.decode(_bytes.sublist(_pos, _pos + n));
        _pos += n;
        return s;
      case IpcTag.buffer:
      case IpcTag.vsBuffer:
        final n = _readVarint();
        final b = _bytes.sublist(_pos, _pos + n);
        _pos += n;
        return b;
      case IpcTag.array:
        final n = _readVarint();
        return [for (var i = 0; i < n; i++) readValue()];
      case IpcTag.object:
        final n = _readVarint();
        final s = utf8.decode(_bytes.sublist(_pos, _pos + n));
        _pos += n;
        return jsonDecode(s);
      case IpcTag.int_:
        return _readVarint();
      default:
        return null;
    }
  }
}

/// Writes VS Code IPC values, mirroring the desktop's serializer.
class IpcWriter {
  final BytesBuilder _out = BytesBuilder();

  void _writeVarint(int value) {
    var v = value;
    if (v == 0) {
      _out.addByte(0);
      return;
    }
    while (v != 0) {
      var b = v & 0x7f;
      v >>= 7;
      if (v > 0) b |= 0x80;
      _out.addByte(b);
    }
  }

  void writeValue(Object? value) {
    if (value == null) {
      _out.addByte(IpcTag.undefined);
    } else if (value is String) {
      final bytes = utf8.encode(value);
      _out.addByte(IpcTag.string);
      _writeVarint(bytes.length);
      _out.add(bytes);
    } else if (value is Uint8List) {
      _out.addByte(IpcTag.buffer);
      _writeVarint(value.length);
      _out.add(value);
    } else if (value is List) {
      _out.addByte(IpcTag.array);
      _writeVarint(value.length);
      for (final v in value) {
        writeValue(v);
      }
    } else if (value is int) {
      _out.addByte(IpcTag.int_);
      _writeVarint(value);
    } else {
      final bytes = utf8.encode(jsonEncode(value));
      _out.addByte(IpcTag.object);
      _writeVarint(bytes.length);
      _out.add(bytes);
    }
  }

  Uint8List takeBytes() => _out.toBytes();
}

/// Returns true for desktop errors like "Session is not active" / "not found".
bool isSessionInactiveIpcError(Object error) {
  final message = _ipcErrorMessage(error);
  return RegExp(r'Session (not found|is not active)', caseSensitive: false)
      .hasMatch(message);
}

String _ipcErrorMessage(Object error) {
  if (error is Exception) return error.toString();
  return error.toString();
}

/// Extract a human-readable message from an IPC promise error.
String formatIpcError(Object? data) {
  if (data is String) return data;
  final map = asStringKeyedMap(data);
  if (map != null) {
    final message = map['message'];
    if (message is String && message.isNotEmpty) return message;
  }
  return data?.toString() ?? 'IPC error';
}

Map<String, dynamic>? asStringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, val) => MapEntry(key.toString(), val));
  }
  return null;
}

/// VS Code IPC encodes **promise/call** arguments as an array of parameters.
///
/// Web client: `getLocalBranches({workspacePath})` → wire args `[{workspacePath}]`.
/// Passing a bare object makes the desktop read `args[0]` as `undefined`.
///
/// Event listens (`onDynamicSessionEvent`) pass the subscription object directly,
/// not wrapped — see [ipcEncodeListenArg].
List<Object?> ipcEncodeCallArgs(Object? arg) {
  if (arg == null) return const [];
  return [arg];
}

/// Event listen payloads are sent as a single value (or undefined when absent).
Object? ipcEncodeListenArg(Object? arg) => arg;

/// A decoded IPC channel response.
class IpcMessage {
  const IpcMessage({required this.type, this.id, this.data});

  final int type;
  final int? id;
  final Object? data;
}

/// Parses one IPC socket-frame body (two serialized values: header[], data).
IpcMessage? parseIpcBody(Uint8List body) {
  final reader = IpcReader(body);
  final header = reader.readValue();
  final data = reader.hasMore ? reader.readValue() : null;
  if (header is! List || header.isEmpty) return null;
  final type = header[0] as int;
  final id = header.length > 1 && header[1] is int ? header[1] as int : null;
  return IpcMessage(type: type, id: id, data: data);
}
