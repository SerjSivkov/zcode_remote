import '../relay/models/remote_task.dart';

/// How the Live workspaces page groups tasks (matches web remote control).
enum TaskOrganizeMode { byWorkspace, timeline }

/// Primary time field used for sorting / timeline buckets.
enum TaskSortBy { created, updated }

DateTime? taskSortTime(RemoteTask task, TaskSortBy sortBy) {
  return switch (sortBy) {
    TaskSortBy.created => task.createdAt ?? task.updatedAt,
    TaskSortBy.updated => task.updatedAt ?? task.createdAt,
  };
}

int compareTasksBySort(RemoteTask a, RemoteTask b, TaskSortBy sortBy) {
  if (a.isRunning != b.isRunning) return a.isRunning ? -1 : 1;
  final at = taskSortTime(a, sortBy) ?? DateTime.fromMillisecondsSinceEpoch(0);
  final bt = taskSortTime(b, sortBy) ?? DateTime.fromMillisecondsSinceEpoch(0);
  return bt.compareTo(at);
}

/// A labeled time bucket for Timeline organize mode.
class TimelineBucket {
  const TimelineBucket({required this.label, required this.tasks});

  final String label;
  final List<RemoteTask> tasks;
}

/// Groups [tasks] into calendar-relative buckets (Today / Yesterday / …).
List<TimelineBucket> groupTasksByTimeline(
  List<RemoteTask> tasks,
  TaskSortBy sortBy,
) {
  final sorted = [...tasks]..sort((a, b) => compareTasksBySort(a, b, sortBy));
  if (sorted.isEmpty) return const [];

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  final weekAgo = today.subtract(const Duration(days: 7));
  final monthAgo = today.subtract(const Duration(days: 30));

  final buckets = <String, List<RemoteTask>>{
    'Today': [],
    'Yesterday': [],
    'Last week': [],
    'Earlier this month': [],
    'Older': [],
  };

  for (final task in sorted) {
    final raw = taskSortTime(task, sortBy);
    final label = _bucketLabel(
      raw == null ? null : DateTime(raw.year, raw.month, raw.day),
      today: today,
      yesterday: yesterday,
      weekAgo: weekAgo,
      monthAgo: monthAgo,
    );
    buckets[label]!.add(task);
  }

  return [
    for (final entry in buckets.entries)
      if (entry.value.isNotEmpty)
        TimelineBucket(label: entry.key, tasks: entry.value),
  ];
}

String _bucketLabel(
  DateTime? day, {
  required DateTime today,
  required DateTime yesterday,
  required DateTime weekAgo,
  required DateTime monthAgo,
}) {
  if (day == null) return 'Older';
  if (!day.isBefore(today)) return 'Today';
  if (!day.isBefore(yesterday)) return 'Yesterday';
  if (!day.isBefore(weekAgo)) return 'Last week';
  if (!day.isBefore(monthAgo)) return 'Earlier this month';
  return 'Older';
}

/// Sorts workspace groups and their tasks by [sortBy].
List<WorkspaceGroup> sortWorkspaceGroups(
  List<WorkspaceGroup> groups,
  TaskSortBy sortBy,
) {
  DateTime? groupTime(WorkspaceGroup g) {
    DateTime? latest;
    for (final t in g.tasks) {
      final u = taskSortTime(t, sortBy);
      if (u == null) continue;
      if (latest == null || u.isAfter(latest)) latest = u;
    }
    return latest;
  }

  final result = [
    for (final g in groups)
      WorkspaceGroup(
        workspacePath: g.workspacePath,
        label: g.label,
        kind: g.kind,
        tasks: [...g.tasks]..sort((a, b) => compareTasksBySort(a, b, sortBy)),
      ),
  ];

  result.sort((a, b) {
    if (a.hasRunning != b.hasRunning) return a.hasRunning ? -1 : 1;
    final at = groupTime(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bt = groupTime(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bt.compareTo(at);
  });
  return result;
}
