import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/zcode_auth.dart';

void main() {
  test('health check failure transitions directly to failed with no-network', () async {
    final client = RelayClient(
      host: 'unreachable.invalid',
      deviceSid: 'd_test',
      passHash: 'hash',
      deviceMid: 'mid',
      appVersion: '4.2.1',
      healthCheck: (_) async => false,
    );
    addTearDown(client.dispose);

    final states = <RelayState>[];
    final errors = <String>[];
    client.stateStream.listen(states.add);
    client.errorStream.listen(errors.add);

    client.connect();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(client.state, RelayState.failed);
    expect(states, contains(RelayState.failed));
    expect(errors.join(' '), contains('no-network'));
  });

  test('successful health check proceeds to connecting with relay token', () async {
    var probed = '';
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_test',
      deviceMid: 'mid',
      appVersion: '4.2.3',
      jwt: 'test-jwt',
      healthCheck: (host) async {
        probed = host;
        return true;
      },
      authService: ZcodeAuthService(
        client: _FakeRelayTokenClient(),
      ),
    );
    addTearDown(client.dispose);

    client.connect();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(probed, 'zcode.z.ai');
    expect(client.state, isNot(RelayState.failed));
  });
}

class _FakeRelayTokenClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          '{"code":0,"msg":"","data":{"token":"test-relay-token"}}',
        ),
      ),
      200,
    );
  }
}


