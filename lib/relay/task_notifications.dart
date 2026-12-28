import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/remote_task.dart';

/// Reason for a task-state notification (web `task-notification` statuses).
enum TaskNotificationKind {
  completed,
  failed,
  permissionRequired,
  inputRequired,
}

/// One notification event derived from a relay snapshot transition.
class TaskNotification {
  const TaskNotification({
    required this.taskId,
    required this.title,
    required this.kind,
    this.body,
  });

  final String taskId;
  final String title;
  final TaskNotificationKind kind;
  final String? body;
}

/// Detects task status transitions and emits notifications.
///
/// Works entirely on the relay snapshot stream, so it needs no extra desktop
/// IPC: a running task that becomes completed / error, or gains a blocking
/// interaction, produces one [TaskNotification]. UI layers can display a
/// snackbar or push a local notification without coupling to the relay.
class TaskNotificationTracker {
  TaskNotificationTracker({this._onNotify});

  final void Function(TaskNotification)? _onNotify;
  final Map<String, TaskStatus> _lastStatus = {};
  final Set<String> _notifiedInteractions = {};
  StreamSubscription<WorkspaceListSnapshot>? _sub;

  void attach(Stream<WorkspaceListSnapshot> snapshots) {
    _sub?.cancel();
    _sub = snapshots.listen(_handleSnapshot);
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }

  void handleSnapshot(WorkspaceListSnapshot snapshot) {
    _handleSnapshot(snapshot);
  }

  void _handleSnapshot(WorkspaceListSnapshot snapshot) {
    for (final task in snapshot.tasks) {
      final previous = _lastStatus[task.taskId];
      _lastStatus[task.taskId] = task.status;
      if (previous == null || previous == task.status) continue;
      if (previous == TaskStatus.running &&
          task.status == TaskStatus.completed) {
        _emit(TaskNotification(
          taskId: task.taskId,
          title: task.title,
          kind: TaskNotificationKind.completed,
        ));
      } else if (previous == TaskStatus.running &&
          task.status == TaskStatus.error) {
        _emit(TaskNotification(
          taskId: task.taskId,
          title: task.title,
          kind: TaskNotificationKind.failed,
        ));
      }
    }
    for (final id in snapshot.pendingInteractionIds) {
      if (!_notifiedInteractions.add(id)) continue;
      final task = snapshot.tasks
          .where((t) => id.contains(t.taskId))
          .firstOrNull;
      _emit(TaskNotification(
        taskId: task?.taskId ?? id,
        title: task?.title ?? id,
        kind: TaskNotificationKind.permissionRequired,
      ));
    }
  }

  void _emit(TaskNotification notification) {
    debugPrint('[task-notification] ${notification.kind} ${notification.title}');
    _onNotify?.call(notification);
  }
}
