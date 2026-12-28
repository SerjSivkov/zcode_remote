import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/conversation_commands.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';
import 'package:zcode_remote/widgets/activity_status_card.dart';

void main() {
  test('WorkflowRunInfo.fromJson parses runs list', () {
    final runs = WorkflowRunInfo.fromJson({
      'runs': [
        {'runId': 'w1', 'status': 'running', 'name': 'Build', 'currentPhase': 'compile'},
      ],
    });
    expect(runs, hasLength(1));
    expect(runs.single.runId, 'w1');
    expect(runs.single.status, 'running');
    expect(runs.single.currentPhase, 'compile');
  });

  test('BackgroundWorkInfo.fromJson parses works and child sessions', () {
    final works = BackgroundWorkInfo.fromJson([
      {'workId': 'b1', 'kind': 'compact', 'status': 'running'},
      {'childSessionId': 'sess_child', 'kind': 'subagent', 'status': 'completed'},
    ]);
    expect(works, hasLength(2));
    expect(works.first.workId, 'b1');
    expect(works.last.workId, 'sess_child');
    expect(works.last.kind, 'subagent');
  });

  test('goal / background command envelopes match web v4', () async {
    final sent = <Map<String, dynamic>>[];
    final service = ConversationCommandService(
      bridge: _Bridge(sent),
      workspacePath: '/ws',
      sessionId: 'sess_1',
    );
    await service.pauseGoal();
    await service.resumeGoal();
    await service.cancelBackgroundWork('b1');
    await service.resumeWorkflowRun('w1');
    final types = sent
        .map((e) => ConversationCommandService.decodeEnvelope(e['envelope'])!.type)
        .toList();
    expect(types, ['pauseGoal', 'resumeGoal', 'cancelBackgroundWork', 'resumeWorkflowRun']);
    expect(
      ConversationCommandService.decodeEnvelope(sent[2]['envelope'])!.payload,
      {'workId': 'b1'},
    );
  });
}

class _Bridge extends RpcBridge {
  _Bridge(this.sent)
      : super(
          workspaceKey: '/ws',
          openBridgeGeneration: 1,
          sendPayload: (_) {},
        );

  final List<Map<String, dynamic>> sent;

  @override
  Future<Object?> call(String channel, String method, [Object? arg]) async {
    sent.add(Map<String, dynamic>.from(arg as Map));
    return {'status': 'accepted'};
  }
}
