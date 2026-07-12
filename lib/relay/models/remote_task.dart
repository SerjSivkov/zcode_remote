import 'package:equatable/equatable.dart';

/// Lifecycle status of a task as reported by the desktop (`displayStatus`).
enum TaskStatus { running, completed, error, unknown }

TaskStatus taskStatusFrom(String? raw) {
  switch (raw) {
    case 'running':
      return TaskStatus.running;
    case 'completed':
      return TaskStatus.completed;
    case 'error':
      return TaskStatus.error;
    default:
      return TaskStatus.unknown;
  }
}

/// A single agent task/session as listed by the desktop over the relay.
///
/// Mirrors an entry of `workspace-list-response.result.tasks`.
class RemoteTask extends Equatable {
  const RemoteTask({
    required this.taskId,
    required this.title,
    required this.status,
    required this.provider,
    required this.workspaceLabel,
    required this.workspacePath,
    required this.workspaceKind,
    required this.createdAt,
    required this.updatedAt,
    required this.archived,
  });

  final String taskId;
  final String title;
  final TaskStatus status;
  final String provider;
  final String workspaceLabel;
  final String workspacePath;
  final String workspaceKind;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool archived;

  bool get isRunning => status == TaskStatus.running;

  static RemoteTask fromJson(Map<String, dynamic> json) {
    DateTime? ms(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;
    return RemoteTask(
      taskId: json['taskId'] as String? ?? '',
      title: (json['title'] as String? ?? '').trim(),
      status: taskStatusFrom(json['displayStatus'] as String?),
      provider: json['provider'] as String? ?? '',
      workspaceLabel: json['workspaceLabel'] as String? ?? '',
      workspacePath: json['workspacePath'] as String? ?? '',
      workspaceKind: json['workspaceKind'] as String? ?? '',
      createdAt: ms(json['createdAt']),
      updatedAt: ms(json['updatedAt']),
      archived: json['archived'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
        taskId,
        title,
        status,
        provider,
        workspaceLabel,
        workspacePath,
        workspaceKind,
        createdAt,
        updatedAt,
        archived,
      ];
}

/// A workspace (project root) known to the desktop.
class RemoteWorkspace extends Equatable {
  const RemoteWorkspace({
    required this.label,
    required this.workspacePath,
    required this.kind,
  });

  final String label;
  final String workspacePath;
  final String kind;

  static RemoteWorkspace fromJson(Map<String, dynamic> json) {
    return RemoteWorkspace(
      label: json['label'] as String? ?? '',
      workspacePath: json['workspacePath'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
    );
  }

  @override
  List<Object?> get props => [label, workspacePath, kind];
}

/// Full snapshot from a `workspace-list-response`.
class WorkspaceListSnapshot extends Equatable {
  const WorkspaceListSnapshot({
    required this.activeTaskId,
    required this.activeWorkspaceKey,
    required this.tasks,
    required this.workspaces,
  });

  final String? activeTaskId;
  final String? activeWorkspaceKey;
  final List<RemoteTask> tasks;
  final List<RemoteWorkspace> workspaces;

  static WorkspaceListSnapshot fromResult(Map<String, dynamic> result) {
    final tasks = (result['tasks'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RemoteTask.fromJson)
        .toList();
    final workspaces = (result['workspaces'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RemoteWorkspace.fromJson)
        .toList();
    return WorkspaceListSnapshot(
      activeTaskId: result['activeTaskId'] as String?,
      activeWorkspaceKey: result['activeWorkspaceKey'] as String?,
      tasks: tasks,
      workspaces: workspaces,
    );
  }

  @override
  List<Object?> get props =>
      [activeTaskId, activeWorkspaceKey, tasks, workspaces];
}
