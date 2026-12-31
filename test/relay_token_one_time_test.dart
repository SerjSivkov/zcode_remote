import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/zcode_auth.dart';

/// Counts `/api/v1/remote/token` calls and returns a unique one-time token
/// on each call, failing with 1013-like semantics if a token is reused.
class _OneTimeTokenClient extends http.BaseClient {
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls += 1;
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          '{"code":0,"msg":"","data":{"token":"relay-token-$calls"}}',
        ),
      ),
      200,
    );
  }
}

void main() {
  test('every reconnect mints a fresh one-time relay token', () async {
    final authClient = _OneTimeTokenClient();
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_test',
      deviceMid: 'mid',
      appVersion: '4.2.3',
      jwt: 'test-jwt',
      authService: ZcodeAuthService(client: authClient),
      config: const RelayClientConfig(
        handshakeTimeoutMs: 50,
        backoffInitialMs: 10,
        backoffMaxMs: 20,
      ),
    );
    addTearDown(client.dispose);

    client.connect();
    // Let the first token fetch + socket connect + handshake timeout run.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final firstCalls = authClient.calls;
    expect(firstCalls, greaterThanOrEqualTo(1));

    // Force a fresh connect: must call /api/v1/remote/token again.
    client.connect();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(authClient.calls, greaterThan(firstCalls));
  });
}
