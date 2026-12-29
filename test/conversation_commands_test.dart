import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/conversation_commands.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

class _FakeCommandBridge extends RpcBridge {
  _FakeCommandBridge(this.sent)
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

void main() {
  group('PendingInteraction.fromJson', () {
    test('parses permission options and actionable flag', () {
      final interaction = PendingInteraction.fromJson({
        'interactionId': 'int_1',
        'payload': {
          'kind': 'permission',
          'toolName': 'Bash',
          'toolCallId': 'tc_1',
          'summary': 'Run rm -rf /tmp/build?',
          'options': [
            {'optionId': 'allow-once', 'kind': 'allowOnce', 'label': 'Approve'},
            {'optionId': 'reject-once', 'kind': 'rejectOnce', 'label': 'Deny'},
          ],
        },
      });
      expect(interaction, isNotNull);
      expect(interaction!.interactionId, 'int_1');
      expect(interaction.kind, 'permission');
      expect(interaction.toolName, 'Bash');
      expect(interaction.isActionable, isTrue);
      expect(interaction.options, hasLength(2));
      expect(interaction.options.first.decisionKind, 'allowOnce');
      expect(interaction.options.last.decisionKind, 'rejectOnce');
    });

    test('filters non-actionable interactions from a list', () {
      final list = PendingInteraction.fromList([
        {
          'interactionId': 'i1',
          'payload': {'kind': 'userInput', 'prompt': 'Which model?'},
        },
        {
          'interactionId': 'i2',
          'payload': {'kind': 'workspaceHookReview'},
        },
      ]);
      expect(list, hasLength(1));
      expect(list.single.kind, 'userInput');
      expect(list.single.displayTitle, 'Which model?');
    });
  });

  group('InteractionAnswer.forOption', () {
    test('maps allowOnce / rejectOnce to decision', () {
      final interaction = PendingInteraction.fromJson({
        'interactionId': 'int_1',
        'payload': {
          'kind': 'permission',
          'toolName': 'Bash',
          'options': [
            {'optionId': 'a', 'kind': 'allowOnce', 'label': 'Approve'},
            {'optionId': 'd', 'kind': 'rejectOnce', 'label': 'Deny'},
          ],
        },
      })!;
      expect(
        InteractionAnswer.forOption(interaction, interaction.options.first)
            .toJson(),
        {'optionId': 'a', 'decision': 'allow'},
      );
      expect(
        InteractionAnswer.forOption(interaction, interaction.options.last)
            .toJson(),
        {'optionId': 'd', 'decision': 'deny'},
      );
    });

    test('allowAlways adds permission rule with scope from detail', () {
      final option = InteractionOption(
        optionId: 'a',
        label: 'Always allow',
        kind: 'allowAlways',
      );
      final answer = option.defaultPermissionResponse({
        'toolName': 'Bash',
        'command': 'git status',
      });
      expect(answer['decision'], 'allow');
      expect(answer['permissionUpdates'], [
        {
          'type': 'addRules',
          'behavior': 'allow',
          'rules': [
            {'toolName': 'Bash', 'ruleContent': 'git status'},
          ],
        },
      ]);
    });
  });

  group('ConversationCommandEnvelope', () {
    test('carries commandId, clientId, sessionId, type, payload, issuedAt', () {
      final envelope = ConversationCommandEnvelope(
        sessionId: 'sess_1',
        type: 'resolveInteraction',
        payload: {
          'interactionId': 'int_1',
          'answer': {'optionId': 'a', 'decision': 'allow'},
        },
        commandId: 'cmd_1',
        issuedAt: 12345,
      );
      final decoded = ConversationCommandService.decodeEnvelope(
        encodeCommandEnvelope(envelope),
      );
      expect(decoded, isNotNull);
      expect(decoded!.commandId, 'cmd_1');
      expect(decoded.sessionId, 'sess_1');
      expect(decoded.type, 'resolveInteraction');
      expect(decoded.clientId, conversationClientId());
      expect(decoded.issuedAt, 12345);
      expect(decoded.payload['interactionId'], 'int_1');
    });

    test('isAccepted handles accepted / duplicate / noop', () {
      expect(
          ConversationCommandService.isAccepted({'status': 'accepted'}), isTrue);
      expect(
          ConversationCommandService.isAccepted({'status': 'duplicate'}), isTrue);
      expect(ConversationCommandService.isAccepted('noop'), isTrue);
      expect(
          ConversationCommandService.isAccepted({'status': 'failed'}), isFalse);
    });

    test('stopGeneration builds a stop envelope with optional execution id', () async {
      final sent = <Map<String, dynamic>>[];
      final service = ConversationCommandService(
        bridge: _FakeCommandBridge(sent),
        workspacePath: '/ws',
        workspaceIdentity: 'ws-1',
        sessionId: 'sess_1',
      );
      await service.stopGeneration(expectedForegroundExecutionId: 'exec_7');
      final envelope = ConversationCommandService.decodeEnvelope(
        sent.single['envelope'],
      )!;
      expect(envelope.type, 'stop');
      expect(envelope.sessionId, 'sess_1');
      expect(envelope.payload['expectedForegroundExecutionId'], 'exec_7');
      expect(sent.single['workspacePath'], '/ws');
      expect(sent.single['workspaceIdentity'], 'ws-1');
    });

    test('editUserQuery builds CAS envelope with target and newText', () async {
      final sent = <Map<String, dynamic>>[];
      final service = ConversationCommandService(
        bridge: _FakeCommandBridge(sent),
        workspacePath: '/ws',
        sessionId: 'sess_1',
      );
      await service.editUserQuery(
        target: {'rowId': 'row_7'},
        newText: 'Fix the bug',
        baseRevision: 3,
        baseLogEpoch: 'log_1',
        mode: 'build',
      );
      final envelope = sent.single['envelope'] as Map<String, dynamic>;
      expect(envelope['type'], 'editUserQuery');
      expect(envelope['baseRevision'], 3);
      expect(envelope['baseLogEpoch'], 'log_1');
      expect(envelope['payload']['target'], {'rowId': 'row_7'});
      expect(envelope['payload']['newText'], 'Fix the bug');
      expect(envelope['payload']['config']['mode'], 'build');
    });

    test('setFollowupMode sends mode envelope', () async {
      final sent = <Map<String, dynamic>>[];
      final service = ConversationCommandService(
        bridge: _FakeCommandBridge(sent),
        workspacePath: '/ws',
        sessionId: 'sess_1',
      );
      await service.setFollowupMode('queue');
      final envelope = ConversationCommandService.decodeEnvelope(
        sent.single['envelope'],
      )!;
      expect(envelope.type, 'setFollowupMode');
      expect(envelope.payload, {'mode': 'queue'});
    });

    test('queue commands carry correct envelope types and payloads', () async {
      final sent = <Map<String, dynamic>>[];
      final service = ConversationCommandService(
        bridge: _FakeCommandBridge(sent),
        workspacePath: '/ws',
        sessionId: 'sess_1',
      );
      await service.sendTextWithDelivery('hello', delivery: 'queue');
      await service.sendTextWithQueueAction(
        'now',
        queueAction: 'clearQueueAndSend',
        queueItemIds: ['q1'],
      );
      await service.runQueueItem('q1');
      await service.editQueueItem(
          queueItemId: 'q2', newText: 'edited', baseRevision: 7);
      await service.removeQueueItem('q2');
      final envelopes = sent
          .map((e) => ConversationCommandService.decodeEnvelope(e['envelope'])!)
          .toList();
      expect(
        envelopes.map((e) => e.type).toList(),
        [
          'sendText',
          'sendText',
          'runQueueItem',
          'editQueueItem',
          'removeQueueItem',
        ],
      );
      expect(envelopes[0].payload['delivery'], 'queue');
      expect(envelopes[1].payload['queueAction'], 'clearQueueAndSend');
      expect(envelopes[3].payload, {'queueItemId': 'q2', 'newText': 'edited'});
      expect(sent[3]['envelope']['baseRevision'], 7);
    });
  });
}
