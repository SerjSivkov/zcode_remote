import 'dart:convert';
import 'dart:typed_data';

import '../relay/ipc_codec.dart';
import '../relay/rpc_bridge.dart';
import '../relay/rpc_dictionary.dart';

/// Interactive terminal over the VS Code `terminal` IPC channel
/// (web `terminalService.create` / `write` / `resize` / `dispose` +
/// `onDynamicData` / `onDynamicExit`).
class RemoteTerminal {
  RemoteTerminal({
    required this.bridge,
    required this.cwd,
    this.cols = 80,
    this.rows = 24,
  });

  final RpcBridge bridge;
  final String cwd;
  final int cols;
  final int rows;

  String? _terminalId;
  int? _dataListenerId;
  int? _exitListenerId;
  final _output = StringBuffer();

  String? get terminalId => _terminalId;
  String get output => _output.toString();

  Future<void> start({
    required void Function(String data) onData,
    required void Function(int? exitCode) onExit,
  }) async {
    final result = await bridge.call(RpcChannels.terminal, 'create', [
      {'cols': cols, 'rows': rows, 'cwd': cwd},
    ]);
    final map = asStringKeyedMap(result);
    final id = map?['id']?.toString();
    if (id == null || id.isEmpty) {
      throw StateError('Terminal create did not return an id');
    }
    _terminalId = id;
    _dataListenerId = bridge.listen(
      RpcChannels.terminal,
      'onDynamicData',
      (data) {
        final text = decodeTerminalData(data);
        _output.write(text);
        onData(text);
      },
      id,
    );
    _exitListenerId = bridge.listen(
      RpcChannels.terminal,
      'onDynamicExit',
      (data) {
        final code = data is num ? data.toInt() : null;
        onExit(code);
      },
      id,
    );
  }

  Future<void> write(String data) async {
    final id = _terminalId;
    if (id == null) return;
    await bridge.call(RpcChannels.terminal, 'write', [
      {'id': id, 'data': data},
    ]);
  }

  Future<void> resize({required int cols, required int rows}) async {
    final id = _terminalId;
    if (id == null) return;
    await bridge.call(RpcChannels.terminal, 'resize', [
      {'id': id, 'cols': cols, 'rows': rows},
    ]);
  }

  void dispose() {
    final id = _terminalId;
    _terminalId = null;
    if (_dataListenerId != null) {
      bridge.disposeListener(_dataListenerId!);
      _dataListenerId = null;
    }
    if (_exitListenerId != null) {
      bridge.disposeListener(_exitListenerId!);
      _exitListenerId = null;
    }
    if (id != null) {
      bridge.call(RpcChannels.terminal, 'dispose', [
        {'id': id},
      ]).catchError((Object _) => const {});
    }
  }

  static String decodeTerminalData(Object? raw) {
    if (raw is String) return raw;
    if (raw is Uint8List) return utf8.decode(raw, allowMalformed: true);
    final map = asStringKeyedMap(raw);
    final data = map?['data'] ?? map?['chunk'] ?? map?['text'];
    if (data is String) return data;
    if (data is Uint8List) return utf8.decode(data, allowMalformed: true);
    return raw?.toString() ?? '';
  }
}
