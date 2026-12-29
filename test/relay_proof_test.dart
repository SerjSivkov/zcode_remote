import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/zcode_auth.dart';

void main() {
  test('RelayClient builds ws2 URI with token and mid', () {
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_EVGT9kWkpCkH19konUEM4C',
      deviceMid: '29aa594c-ede4-4757-958b-10c3de453ce5',
      appVersion: '4.2.3',
      healthCheck: (_) async => false,
    );
    addTearDown(client.dispose);

    final uri = client.wsUri('relay-token-123');
    expect(uri.scheme, 'wss');
    expect(uri.host, 'zcode.z.ai');
    expect(uri.path, '/api/v1/remote/ws2');
    expect(uri.queryParameters['token'], 'relay-token-123');
    expect(uri.queryParameters['mid'], '29aa594c-ede4-4757-958b-10c3de453ce5');
  });

  test('ZcodeAuthException carries stable reason', () {
    const e = ZcodeAuthException('auth-required');
    expect(e.reason, 'auth-required');
    expect(e.toString(), contains('auth-required'));
  });
}
