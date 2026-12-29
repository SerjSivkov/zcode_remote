import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/remote_terminal.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

class _FakeBridge extends RpcBridge {
  _FakeBridge(this.calls)
      : super(
          workspaceKey: '/ws',
          openBridgeGeneration: 1,
          sendPayload: (_) {},
        );

  final List<(String, String, Object?)> calls;

  @override
  Future<Object?> call(String channel, String method, [Object? arg]) async {
    calls.add((channel, method, arg));
    if (method == 'create') return {'id': 'pty_1'};
    return {};
  }
}

void main() {
  test('creates terminal, listens for data and writes commands', () async {
    final calls = <(String, String, Object?)>[];
    final bridge = _FakeBridge(calls);
    addTearDown(bridge.dispose);
    final terminal = RemoteTerminal(bridge: bridge, cwd: '/ws');
    final chunks = <String>[];

    await terminal.start(
      onData: chunks.add,
      onExit: (_) {},
    );
    expect(terminal.terminalId, 'pty_1');
    expect(calls.first.$2, 'create');
    expect(calls.first.$3, [
      {'cols': 80, 'rows': 24, 'cwd': '/ws'},
    ]);

    await terminal.write('ls\r');
    expect(calls.last.$2, 'write');
    expect(calls.last.$3, [
      {'id': 'pty_1', 'data': 'ls\r'},
    ]);

    terminal.dispose();
    expect(calls.last.$2, 'dispose');
  });

  test('_decodeTerminalData handles string, bytes and envelope', () {
    expect(RemoteTerminal.decodeTerminalData('hi'), 'hi');
    expect(
      RemoteTerminal.decodeTerminalData(Uint8List.fromList(utf8.encode('ab'))),
      'ab',
    );
    expect(
      RemoteTerminal.decodeTerminalData({'data': 'ok'}),
      'ok',
    );
  });
}
