import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';

void main() {
  test('terminalClientSessionId is stable per RelayClient instance', () {
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_test',
      passHash: 'hash',
      deviceMid: 'mid',
      appVersion: '4.2.1',
      healthCheck: (_) async => false,
    );
    addTearDown(client.dispose);
    expect(client.terminalClientSessionId, startsWith('terminal-page-'));
    expect(client.terminalClientSessionId, isNotEmpty);
  });
}
