import 'package:zcode_remote/relay/relay_client.dart';

/// Live smoke test of the Dart RelayClient against the real relay.
/// Run: dart run tool/live_check.dart
Future<void> main() async {
  final client = RelayClient(
    host: 'zcode.z.ai',
    deviceSid: 'd_EVGT9kWkpCkH19konUEM4C',
    passHash: 'tT75IOLx4v5bqNP0dMkqZHNlRGKg4lXoWi8eqreWHDI=',
    deviceMid: '29aa594c-ede4-4757-958b-10c3de453ce5',
    appVersion: '3.3.4',
  );

  client.stateStream.listen((s) => print('[state] $s'));
  client.errorStream.listen((e) => print('[error] $e'));
  client.snapshotStream.listen((snap) {
    print('[snapshot] activeTask=${snap.activeTaskId}');
    print('[snapshot] tasks=${snap.tasks.length}, '
        'workspaces=${snap.workspaces.length}');
    final running = snap.tasks.where((t) => t.isRunning).toList();
    for (final t in running) {
      print('  RUNNING: ${t.title} @ ${t.workspaceLabel}');
    }
  });

  client.connect();
  await Future<void>.delayed(const Duration(seconds: 6));
  await client.dispose();
  print('done');
}
