import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';
import 'package:zcode_remote/relay/task_notifications.dart';

void main() {
  WorkspaceListSnapshot snapshot(
    String status, {
    String taskId = 't1',
    List<String> pending = const [],
  }) =>
      WorkspaceListSnapshot(
        activeTaskId: taskId,
        activeWorkspaceKey: '/ws',
        tasks: [
          RemoteTask.fromJson({
            'taskId': taskId,
            'title': 'Fix bug',
            'displayStatus': status,
            'workspacePath': '/ws',
          }),
        ],
        workspaces: const [],
        pendingInteractionIds: pending,
      );

  test('emits once when a running task completes', () {
    final events = <TaskNotification>[];
    final tracker = TaskNotificationTracker(onNotify: events.add);
    tracker.handleSnapshot(snapshot('running'));
    tracker.handleSnapshot(snapshot('completed'));
    tracker.handleSnapshot(snapshot('completed'));
    expect(events, hasLength(1));
    expect(events.single.kind, TaskNotificationKind.completed);
    expect(events.single.title, 'Fix bug');
  });

  test('emits on running -> error', () {
    final events = <TaskNotification>[];
    final tracker = TaskNotificationTracker(onNotify: events.add);
    tracker.handleSnapshot(snapshot('running'));
    tracker.handleSnapshot(snapshot('error'));
    expect(events.single.kind, TaskNotificationKind.failed);
  });

  test('emits once per new pending interaction', () {
    final events = <TaskNotification>[];
    final tracker = TaskNotificationTracker(onNotify: events.add);
    tracker.handleSnapshot(snapshot('running', pending: ['int_1']));
    tracker.handleSnapshot(snapshot('running', pending: ['int_1', 'int_2']));
    expect(events, hasLength(2));
    expect(events.every((e) => e.kind == TaskNotificationKind.permissionRequired), isTrue);
  });
}
