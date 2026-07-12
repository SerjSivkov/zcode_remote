import 'package:zcode_remote/relay/message_store.dart';
import 'package:zcode_remote/relay/models/chat_message.dart';
import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/rpc_dictionary.dart';

/// Live end-to-end check of the INCREMENTAL chat pipeline:
/// RelayClient -> openBridge -> onInitialize -> subscribe -> MessageStore.
/// Seeds from snapshot, then applies session.event deltas in place.
/// Run: dart run tool/chat_check.dart
Future<void> main() async {
  const wsKey = '/Users/serjsivkov/mobile_development_way';
  final relay = RelayClient(
    host: 'zcode.z.ai',
    deviceSid: 'd_EVGT9kWkpCkH19konUEM4C',
    passHash: 'tT75IOLx4v5bqNP0dMkqZHNlRGKg4lXoWi8eqreWHDI=',
    deviceMid: '29aa594c-ede4-4757-958b-10c3de453ce5',
    appVersion: '3.3.4',
  );

  final store = MessageStore();
  var deltaCount = 0;
  String? taskId;

  relay.snapshotStream.listen((snap) {
    if (taskId != null) return;
    final running = snap.tasks.firstWhere(
      (t) => t.workspacePath == wsKey && t.isRunning,
      orElse: () => snap.tasks.first,
    );
    taskId = running.taskId;
    print('[relay] task: ${running.title} -> open bridge');

    final bridge = relay.openBridge(wsKey, taskId: taskId);
    var gapCount = 0;
    bridge.onGap.listen((g) {
      gapCount++;
      print('[GAP #$gapCount] $g');
    });
    bridge.onInitialize.listen((_) {
      print('[bridge] initialized -> subscribe');
      bridge.listen(
        RpcChannels.session,
        RpcEvents.dynamicSessionEvent,
        (data) {
          if (data is! Map<String, dynamic>) return;
          if (data['type'] == SessionEventType.snapshot) {
            store.applySnapshot(data['snapshot']);
            print('[store] snapshot seeded: ${store.messages.length} messages');
          } else if (data['type'] == SessionEventType.sessionEvent) {
            final event = data['event'];
            if (event is Map<String, dynamic>) {
              final before = _lastAssistantLen(store);
              final mutated = store.applySessionEvent(event);
              if (mutated) {
                deltaCount++;
                final after = _lastAssistantLen(store);
                print('[delta #$deltaCount] type=${event['type']} '
                    'kind=${(event['payload'] as Map?)?['kind']} '
                    'lastAssistantChars: $before -> $after');
              }
            }
          }
        },
        SessionSubscription(workspacePath: wsKey, sessionId: taskId!).toArg(),
      );
    });
  });

  relay.connect();
  await Future<void>.delayed(const Duration(seconds: 30));
  await relay.dispose();
  print('done: $deltaCount deltas applied incrementally, '
      'final ${store.messages.length} messages');
}

int _lastAssistantLen(MessageStore store) {
  final assistants =
      store.messages.where((m) => m.role == ChatRole.assistant).toList();
  if (assistants.isEmpty) return 0;
  var chars = 0;
  for (final p in assistants.last.parts) {
    if (p is TextPart) chars += p.text.length;
    if (p is ReasoningPart) chars += p.text.length;
  }
  return chars;
}
