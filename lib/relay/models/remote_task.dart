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
    this.pinned = false,
    this.unread = false,
    this.workspaceIdentity,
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
  final bool pinned;
  final bool unread;
  final String? workspaceIdentity;

  bool get isRunning => status == TaskStatus.running;

  static RemoteTask fromJson(Map<String, dynamic> json) {
    DateTime? ms(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;
    // Desktop v4.2.3+ controller items carry `meta`/`membership` instead of
    // the flat legacy `workspace-list-response.result.tasks` fields.
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>() ?? json;
    final membership =
        (json['membership'] as Map?)?.cast<String, dynamic>() ?? const {};
    final address =
        (json['address'] as Map?)?.cast<String, dynamic>() ?? const {};
    final statusRaw = meta['displayStatus'] ??
        meta['status'] ??
        json['displayStatus'] ??
        json['liveStatus'] ??
        json['status'];
    final created = meta['createdAt'] ?? json['createdAt'];
    final updated = meta['updatedAt'] ?? json['updatedAt'];
    final workspacePath = (meta['workspacePath'] ??
        address['workspacePath'] ??
        json['workspacePath']) as String? ?? '';
    final workspaceIdentity = (meta['workspaceIdentity'] ??
        address['workspaceIdentity'] ??
        json['workspaceIdentity']) as String?;
    return RemoteTask(
      taskId: (meta['taskId'] ?? address['taskId'] ?? json['taskId']) as String? ?? '',
      title: (meta['title'] as String? ?? json['title'] as String? ?? '').trim(),
      status: taskStatusFrom(statusRaw?.toString()),
      provider: meta['provider'] as String? ?? json['provider'] as String? ?? '',
      workspaceLabel:
          json['workspaceLabel'] as String? ?? _workspaceLabel(workspacePath),
      workspacePath: workspacePath,
      workspaceKind: json['workspaceKind'] as String? ?? '',
      createdAt: ms(created),
      updatedAt: ms(updated),
      archived: membership['archived'] as bool? ?? json['archived'] as bool? ?? false,
      pinned: membership['pinned'] as bool? ?? json['pinned'] as bool? ?? false,
      unread: meta['unreadAt'] != null || json['unread'] == true,
      workspaceIdentity: workspaceIdentity,
    );
  }

  static String _workspaceLabel(String path) {
    final trimmed = path.replaceAll(RegExp(r'/+$'), '');
    final slash = trimmed.lastIndexOf('/');
    final base = slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
    return base;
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
        pinned,
        unread,
        workspaceIdentity,
      ];
}

/// A workspace (project root) known to the desktop.
class RemoteWorkspace extends Equatable {
  const RemoteWorkspace({
    required this.label,
    required this.workspacePath,
    required this.kind,
    this.workspaceIdentity,
  });

  final String label;
  final String workspacePath;
  final String kind;
  final String? workspaceIdentity;

  static RemoteWorkspace fromJson(Map<String, dynamic> json) {
    return RemoteWorkspace(
      label: json['label'] as String? ?? '',
      workspacePath: json['workspacePath'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      workspaceIdentity: json['workspaceIdentity'] as String?,
    );
  }

  @override
  List<Object?> get props => [label, workspacePath, kind, workspaceIdentity];
}

/// Full snapshot from a `workspace-list-response`.
class WorkspaceListSnapshot extends Equatable {
  const WorkspaceListSnapshot({
    required this.activeTaskId,
    required this.activeWorkspaceKey,
    required this.tasks,
    required this.workspaces,
    this.pendingInteractionIds = const [],
    this.controllerItems,
  });

  final String? activeTaskId;
  final String? activeWorkspaceKey;
  final List<RemoteTask> tasks;
  final List<RemoteWorkspace> workspaces;
  final List<String> pendingInteractionIds;

  /// Raw `window-controller.listTaskList` items (v4.2.3+ controller payload).
  /// Null when the snapshot came from a legacy `result.tasks` payload.
  final List<Map<String, dynamic>>? controllerItems;

  /// Merges controller-fetched tasks into the snapshot while preserving the
  /// legacy `tasks` when the controller has not returned any items yet.
  ///
  /// The controller query is workspace-scoped, so union by taskId with the
  /// existing tasks instead of discarding them.
  WorkspaceListSnapshot withControllerItems(List<Map<String, dynamic>> items) {
    final tasks = items.isEmpty
        ? this.tasks
        : () {
            final merged = <String, RemoteTask>{
              for (final t in this.tasks) t.taskId: t,
            };
            for (final item in items) {
              final task = RemoteTask.fromJson(item);
              if (task.taskId.isNotEmpty) merged[task.taskId] = task;
            }
            return merged.values.toList(growable: false);
          }();
    return WorkspaceListSnapshot(
      activeTaskId: activeTaskId,
      activeWorkspaceKey: activeWorkspaceKey,
      tasks: tasks,
      workspaces: workspaces,
      pendingInteractionIds: pendingInteractionIds,
      controllerItems: items,
    );
  }

  static WorkspaceListSnapshot fromResult(Map<String, dynamic> result) {
    final rawTasks = result['tasks'] as List? ?? const [];
    final tasks = rawTasks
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
      controllerItems: rawTasks.isNotEmpty ? null : const [],
      pendingInteractionIds: (result['pendingInteractionIds'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
        activeTaskId,
        activeWorkspaceKey,
        tasks,
        workspaces,
        pendingInteractionIds,
        controllerItems,
      ];
}

/// A workspace (directory) with its tasks, for the grouped Live view.
///
/// Mirrors the desktop web layout: each project root is a collapsible card
/// listing the chats/tasks that belong to it.
class WorkspaceGroup extends Equatable {
  const WorkspaceGroup({
    required this.workspacePath,
    required this.label,
    required this.kind,
    required this.tasks,
  });

  final String workspacePath;
  final String label;
  final String kind;

  /// Tasks in this workspace, already sorted (running first, then recent).
  final List<RemoteTask> tasks;

  int get taskCount => tasks.length;

  bool get hasRunning => tasks.any((t) => t.isRunning);

  /// Most recent activity across the group's tasks, for the "Updated" hint.
  DateTime? get updatedAt {
    DateTime? latest;
    for (final t in tasks) {
      final u = t.updatedAt ?? t.createdAt;
      if (u == null) continue;
      if (latest == null || u.isAfter(latest)) latest = u;
    }
    return latest;
  }

  /// A display label, falling back to the path's basename when unlabelled.
  String get displayLabel {
    if (label.trim().isNotEmpty) return label.trim();
    final trimmed = workspacePath.replaceAll(RegExp(r'/+$'), '');
    final slash = trimmed.lastIndexOf('/');
    final base = slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
    return base.isEmpty ? workspacePath : base;
  }

  @override
  List<Object?> get props => [workspacePath, label, kind, tasks];
}

/// Compares two tasks: running first, then most-recently updated.
int compareTasksByActivity(RemoteTask a, RemoteTask b) {
  if (a.isRunning != b.isRunning) return a.isRunning ? -1 : 1;
  final au = a.updatedAt ?? a.createdAt ?? DateTime(0);
  final bu = b.updatedAt ?? b.createdAt ?? DateTime(0);
  return bu.compareTo(au);
}

/// Groups [tasks] by `workspacePath`, enriching each group with metadata from
/// [workspaces] when available. Also includes workspaces that currently have
/// no tasks (matching the web remote-control list). Tasks within a group and
/// the groups themselves are sorted: anything running first, then by most
/// recent activity.
List<WorkspaceGroup> groupTasksByWorkspace(
  List<RemoteTask> tasks,
  List<RemoteWorkspace> workspaces,
) {
  final wsByPath = {for (final w in workspaces) w.workspacePath: w};
  final buckets = <String, List<RemoteTask>>{};
  final order = <String>[];

  for (final t in tasks) {
    final key = t.workspacePath;
    final bucket = buckets.putIfAbsent(key, () {
      order.add(key);
      return [];
    });
    bucket.add(t);
  }

  for (final w in workspaces) {
    buckets.putIfAbsent(w.workspacePath, () {
      order.add(w.workspacePath);
      return [];
    });
  }

  final groups = <WorkspaceGroup>[];
  for (final key in order) {
    final ws = wsByPath[key];
    final groupTasks = [...buckets[key]!]..sort(compareTasksByActivity);
    final sample = groupTasks.isEmpty ? null : groupTasks.first;
    groups.add(WorkspaceGroup(
      workspacePath: key,
      label: ws?.label.isNotEmpty == true
          ? ws!.label
          : (sample?.workspaceLabel ?? ''),
      kind: ws?.kind.isNotEmpty == true
          ? ws!.kind
          : (sample?.workspaceKind ?? ''),
      tasks: groupTasks,
    ));
  }

  groups.sort((a, b) {
    if (a.hasRunning != b.hasRunning) return a.hasRunning ? -1 : 1;
    final au = a.updatedAt ?? DateTime(0);
    final bu = b.updatedAt ?? DateTime(0);
    return bu.compareTo(au);
  });
  return groups;
}
