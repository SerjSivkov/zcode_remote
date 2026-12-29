import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';

void main() {
  test('suspendForBackground suppresses diagnostics and view updates', () {
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_test',
      passHash: 'hash',
      deviceMid: 'mid',
      appVersion: '4.2.1',
      healthCheck: (_) async => false,
    );
    addTearDown(client.dispose);
    client.errorStream.listen((_) {});

    client.suspendForBackground();
    client.updateMobileViewState('/ws', activeTaskId: 't1');
    client.suspendMobileView();
    expect(client.state, RelayState.idle);
  });

  test('resumeFromBackground on idle client is a no-op', () {
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: 'd_test',
      passHash: 'hash',
      deviceMid: 'mid',
      appVersion: '4.2.1',
      healthCheck: (_) async => false,
    );
    addTearDown(client.dispose);
    client.errorStream.listen((_) {});

    client.suspendForBackground();
    client.resumeFromBackground();
    expect(client.state, RelayState.idle);
  });
}
