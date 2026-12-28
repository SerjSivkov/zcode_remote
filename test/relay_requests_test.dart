import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_requests.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  group('RelayRequestRegistry', () {
    test('resolves bootstrap-request by requestId and zcode_type', () async {
      final sent = <Map<String, dynamic>>[];
      final registry = RelayRequestRegistry(
        sendPayload: (payload) {
          sent.add(payload);
          return true;
        },
      );
      addTearDown(registry.dispose);

      final future = registry.request(
        {
          'zcode_type': 'bootstrap-request',
          'requestId': 'bootstrap-1',
          'terminalClientSessionId': 'terminal-page-1',
        },
        (r) => r['zcode_type'] == 'bootstrap-response',
      );
      expect(sent.single['terminalClientSessionId'], 'terminal-page-1');

      // Wrong requestId does not settle the request.
      expect(
        registry.acceptPayload({
          'zcode_type': 'bootstrap-response',
          'requestId': 'bootstrap-other',
        }),
        isFalse,
      );
      expect(
        registry.acceptPayload({
          'zcode_type': 'bootstrap-response',
          'requestId': 'bootstrap-1',
          'result': {'desktopAppVersion': '4.2.1'},
        }),
        isTrue,
      );
      final response = await future;
      expect(response['result']['desktopAppVersion'], '4.2.1');
    });

    test('rejects on app-error with matching requestId', () async {
      final registry = RelayRequestRegistry(sendPayload: (_) => true);
      addTearDown(registry.dispose);

      final future = registry.request(
        {'zcode_type': 'workspace-reconnect-request', 'requestId': 'r-1'},
        (r) => r['zcode_type'] == 'workspace-reconnect-response',
      );
      expect(
        registry.acceptPayload({
          'zcode_type': 'app-error',
          'requestId': 'r-1',
          'reason': 'workspace-closed',
          'error': 'No workspace',
        }),
        isTrue,
      );
      await expectLater(future, throwsA(isA<StateError>().having((e) => e.message, 'message', contains('workspace-closed'))));
    });

    test('times out when the desktop never responds', () async {
      final registry = RelayRequestRegistry(
        sendPayload: (_) => true,
        timeoutMs: 20,
      );
      addTearDown(registry.dispose);

      final future = registry.request(
        {'zcode_type': 'bootstrap-request', 'requestId': 'r-timeout'},
        (r) => r['zcode_type'] == 'bootstrap-response',
      );
      await expectLater(future, throwsA(isA<StateError>().having((e) => e.message, 'message', contains('desktop-bootstrap-timeout'))));
    });

    test('rejects immediately when transport cannot send', () async {
      final registry = RelayRequestRegistry(sendPayload: (_) => false);
      addTearDown(registry.dispose);

      final future = registry.request(
        {'zcode_type': 'bootstrap-request', 'requestId': 'r-unsent'},
        (r) => r['zcode_type'] == 'bootstrap-response',
      );
      await expectLater(future, throwsA(isA<StateError>().having((e) => e.message, 'message', contains('relay-unavailable'))));
    });
  });

  group('RpcBridge v4 bridge-open', () {
    test('sends v4 fields and correlates workspace-bridge-ready by requestId', () {
      final sent = <Map<String, dynamic>>[];
      final bridge = RpcBridge(
        workspaceKey: '/ws',
        openBridgeGeneration: 4,
        terminalClientSessionId: 'terminal-page-1',
        recoveryId: 'rec-7',
        taskHostId: 'local',
        project: {'projectId': 'p-1'},
        openRequestId: 'workspace-bridge-req-1',
        sendPayload: sent.add,
      );
      addTearDown(bridge.dispose);

      bridge.open();
      final open = sent.single;
      expect(open['zcode_type'], 'workspace-bridge-open');
      expect(open['terminalClientSessionId'], 'terminal-page-1');
      expect(open['requestId'], 'workspace-bridge-req-1');
      expect(open['bridgeGeneration'], 4);
      expect(open['recoveryId'], 'rec-7');
      expect(open['taskHostId'], 'local');
      expect(open['project'], {'projectId': 'p-1'});

      // A ready reply with a different requestId is ignored.
      bridge.acceptBridgeReady({
        'zcode_type': 'workspace-bridge-ready',
        'bridgeSessionId': bridge.bridgeSessionId,
        'requestId': 'other-req',
        'bridge': {'bridgeGeneration': 4, 'recoveryId': 'rec-8'},
      });
      expect(bridge.isReady, isFalse);

      bridge.acceptBridgeReady({
        'zcode_type': 'workspace-bridge-ready',
        'bridgeSessionId': bridge.bridgeSessionId,
        'requestId': 'workspace-bridge-req-1',
        'bridge': {'bridgeGeneration': 4, 'recoveryId': 'rec-8'},
      });
      expect(bridge.isReady, isTrue);
      expect(bridge.identity?.recoveryId, 'rec-8');
    });
  });
}
