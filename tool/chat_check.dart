import 'package:zcode_remote/relay/models/chat_message.dart';
import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/rpc_dictionary.dart';

/// Live end-to-end check of the chat pipeline using the real Dart stack:
/// RelayClient -> openBridge -> onInitialize -> subscribe -> parse messages.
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

  String? taskId;
  relay.snapshotStream.listen((snap) {
    if (taskId != null) return;
    final running = snap.tasks.firstWhere(
      (t) => t.workspacePath == wsKey && t.isRunning,
      orElse: () => snap.tasks.first,
    );
    taskId = running.taskId;
    print('[relay] task: ${running.title} ($taskId) -> open bridge');

    final bridge = relay.openBridge(wsKey, taskId: taskId);
    bridge.onInitialize.listen((_) {
      print('[bridge] initialized -> subscribe session');
      bridge.listen(
        RpcChannels.session,
        RpcEvents.dynamicSessionEvent,
        (data) {
          if (data is! Map<String, dynamic>) return;
          if (data['type'] == SessionEventType.snapshot) {
            final messages = parseSnapshotMessages(data['snapshot']);
            print('[chat] parsed ${messages.length} messages');
            final counts = <String, int>{};
            for (final m in messages) {
              for (final p in m.parts) {
                final k = p.runtimeType.toString();
                counts[k] = (counts[k] ?? 0) + 1;
              }
            }
            print('[chat] part types: $counts');
            final last = messages.isNotEmpty ? messages.last : null;
            if (last != null) {
              print('[chat] last message role=${last.role} '
                  'parts=${last.parts.length}');
            }
          }
        },
        SessionSubscription(workspacePath: wsKey, sessionId: taskId!).toArg(),
      );
    });
  });

  relay.connect();
  await Future<void>.delayed(const Duration(seconds: 8));
  await relay.dispose();
  print('done');
}
