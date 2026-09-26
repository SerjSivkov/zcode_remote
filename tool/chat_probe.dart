import 'dart:async';

import 'package:zcode_remote/relay/relay_client.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';
import 'package:zcode_remote/relay/rpc_dictionary.dart';

/// Step-by-step probe of the chat-open pipeline against the live desktop:
/// bridge -> resumeSession -> legacy session event -> readSession ->
/// getTaskSnapshot -> v4 conversation frame events.
/// Run: dart run tool/chat_probe.dart
Future<void> main() async {
  const wsKey = '/Users/serjsivkov/mobile_development_way';
  final relay = RelayClient(
    host: 'zcode.z.ai',
    deviceSid: 'd_EVGT9kWkpCkH19konUEM4C',
    passHash: 'tT75IOLx4v5bqNP0dMkqZHNlRGKg4lXoWi8eqreWHDI=',
    deviceMid: '29aa594c-ede4-4757-958b-10c3de453ce5',
    appVersion: '3.3.4',
  );

  relay.errorStream.listen((e) => print('[relay:error] $e'));
  relay.connect();

  final snap = await relay.snapshotStream.first
      .timeout(const Duration(seconds: 15));
  final running = snap.tasks.where((t) => t.isRunning).toList();
  final task = running.isNotEmpty
      ? running.firstWhere(
          (t) => t.workspacePath == wsKey,
          orElse: () => running.first,
        )
      : snap.tasks.first;
  print('[task] ${task.title} @ ${task.workspacePath} (${task.taskId})');

  final bridge = relay.openBridge(task.workspacePath, taskId: task.taskId);
  bridge.onBridgeError.listen((r) => print('[bridge-error] $r'));

  try {
    await bridge.channelReady.timeout(const Duration(seconds: 20));
    print('[bridge] ready+initialized (ok)');
    final id = bridge.identity;
    print('[bridge] identity: session=${id?.bridgeSessionId} '
        'generation=${id?.bridgeGeneration} recovery=${id?.recoveryId}');
  } catch (e) {
    print('[bridge] NOT ready: $e');
    await relay.dispose();
    return;
  }

  final scope = {
    'workspacePath': task.workspacePath,
    'sessionId': task.taskId,
  };

  // 1. resumeSession (ChatCubit._ensureSessionActive)
  await _step(
    'resumeSession',
    () => bridge
        .call(RpcChannels.session, 'resumeSession', scope)
        .timeout(const Duration(seconds: 15)),
  );

  // 2. legacy session event subscription
  var legacyEvents = 0;
  final legacySub = bridge.listen(
    RpcChannels.session,
    RpcEvents.dynamicSessionEvent,
    (data) {
      legacyEvents++;
      final map = data is Map ? data : null;
      print('[legacy-event #$legacyEvents] type=${map?['type']} '
          'keys=${map?.keys.take(6).toList()}');
    },
    {
      ...scope,
      'deliveryKind': 'desktop-continuous',
      'includeSnapshot': true,
    },
  );
  await Future<void>.delayed(const Duration(seconds: 8));
  print('[legacy] onDynamicSessionEvent events: $legacyEvents');
  bridge.disposeListener(legacySub);

  // 3. readSession (ChatCubit snapshot fallback)
  await _step('readSession', () => bridge.call(
        RpcChannels.session,
        'readSession',
        {...scope, 'deliveryKind': 'desktop-continuous'},
      ).timeout(const Duration(seconds: 15)));

  // 4. getTaskSnapshot (ChatCubit second fallback)
  await _step('getTaskSnapshot', () => bridge.call(
        RpcChannels.task,
        'getTaskSnapshot',
        {
          'taskId': task.taskId,
          'workspacePath': task.workspacePath,
          'clientMode': 'desktop-continuous',
        },
      ).timeout(const Duration(seconds: 15)));

  // 5. v4 conversation frame subscription candidates
  for (final channel in [RpcChannels.session, RpcChannels.task]) {
    var count = 0;
    final id = bridge.listen(
      channel,
      'onDynamicConversationFrame',
      (data) {
        count++;
        final map = data is Map ? data : null;
        print('[$channel.onDynamicConversationFrame #$count] '
            'keys=${map?.keys.take(8).toList()}');
      },
      scope,
    );
    await Future<void>.delayed(const Duration(seconds: 5));
    print('[$channel.onDynamicConversationFrame] events: $count');
    bridge.disposeListener(id);
  }

  await relay.dispose();
  print('done: lastAckedMessageSeq=${bridge.lastAckedMessageSeq}');
}

Future<void> _step(String name, Future<Object?> Function() run) async {
  try {
    final result = await run();
    print('[$name] OK: ${_brief(result)}');
  } catch (e) {
    print('[$name] FAIL: $e');
  }
}

String _brief(Object? value) {
  final text = value.toString();
  return text.length > 300 ? '${text.substring(0, 300)}…' : text;
}
