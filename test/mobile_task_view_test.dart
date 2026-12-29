import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/mobile_task_view.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  test('responds to desktop epoch request with seq and current view', () {
    final sent = <Map<String, dynamic>>[];
    final reporter = MobileTaskViewReporter(sent.add);
    reporter.updateView('/ws', activeTaskId: 't1');
    expect(sent, isEmpty); // no epoch yet

    expect(
      reporter.acceptRequest({
        'zcode_type': 'mobile-task-view-request',
        'epoch': 42,
      }),
      isTrue,
    );
    expect(sent, hasLength(1));
    expect(sent.single['zcode_type'], 'mobile-task-view-update');
    expect(sent.single['epoch'], '42');
    expect(sent.single['seq'], 1);
    expect(sent.single['view'], {'activeWorkspaceKey': '/ws', 'activeTaskId': 't1'});

    reporter.suspend();
    expect(sent.last['seq'], 2);
    expect(sent.last['view'], isNull);
  });

  test('resetting seq on a new epoch and carries bridge identity', () {
    final sent = <Map<String, dynamic>>[];
    final reporter = MobileTaskViewReporter(sent.add);
    final bridge = RpcBridge(
      workspaceKey: '/ws',
      openBridgeGeneration: 3,
      sendPayload: (_) {},
    );
    addTearDown(bridge.dispose);

    reporter.acceptRequest({'zcode_type': 'mobile-task-view-request', 'epoch': 'e1'});
    reporter.setBridge(bridge);
    expect(sent.last['bridgeSessionId'], bridge.bridgeSessionId);
    expect(sent.last['bridgeGeneration'], 3);
    final seqBefore = sent.last['seq'] as int;

    reporter.acceptRequest({'zcode_type': 'mobile-task-view-request', 'epoch': 'e2'});
    expect(sent.last['epoch'], 'e2');
    expect(sent.last['seq'], 1);
    expect(seqBefore, greaterThanOrEqualTo(1));
  });
}
