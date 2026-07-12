import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';
import 'package:zcode_remote/utils/task_organize.dart';

RemoteTask task({
  required String id,
  required String path,
  String label = '',
  TaskStatus status = TaskStatus.completed,
  DateTime? created,
  DateTime? updated,
}) {
  return RemoteTask(
    taskId: id,
    title: 'Task $id',
    status: status,
    provider: 'x',
    workspaceLabel: label,
    workspacePath: path,
    workspaceKind: 'local',
    createdAt: created,
    updatedAt: updated,
    archived: false,
  );
}

void main() {
  group('groupTasksByTimeline', () {
    test('buckets by calendar day relative to now', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 12);
      final yesterday = today.subtract(const Duration(days: 1));
      final lastWeek = today.subtract(const Duration(days: 3));
      final older = today.subtract(const Duration(days: 40));

      final buckets = groupTasksByTimeline(
        [
          task(id: 't', path: '/a', updated: today),
          task(id: 'y', path: '/b', updated: yesterday),
          task(id: 'w', path: '/c', updated: lastWeek),
          task(id: 'o', path: '/d', updated: older),
        ],
        TaskSortBy.updated,
      );

      expect(
        buckets.map((b) => b.kind).toList(),
        [
          TimelineBucketKind.today,
          TimelineBucketKind.yesterday,
          TimelineBucketKind.lastWeek,
          TimelineBucketKind.older,
        ],
      );
      expect(buckets[0].tasks.single.taskId, 't');
      expect(buckets[1].tasks.single.taskId, 'y');
      expect(buckets[2].tasks.single.taskId, 'w');
      expect(buckets[3].tasks.single.taskId, 'o');
    });

    test('sorts by created time when requested', () {
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day, 12);
      final newerCreated = day.subtract(const Duration(hours: 1));
      final olderCreated = day.subtract(const Duration(hours: 5));

      final buckets = groupTasksByTimeline(
        [
          task(
            id: 'old-created',
            path: '/a',
            created: olderCreated,
            updated: day,
          ),
          task(
            id: 'new-created',
            path: '/a',
            created: newerCreated,
            updated: day.subtract(const Duration(hours: 4)),
          ),
        ],
        TaskSortBy.created,
      );

      expect(buckets.single.kind, TimelineBucketKind.today);
      expect(buckets.single.tasks.map((t) => t.taskId).toList(), [
        'new-created',
        'old-created',
      ]);
    });
  });

  group('sortWorkspaceGroups', () {
    test('orders groups by selected sort field', () {
      final now = DateTime.now();
      final groups = [
        WorkspaceGroup(
          workspacePath: '/old',
          label: 'old',
          kind: 'local',
          tasks: [
            task(
              id: '1',
              path: '/old',
              updated: now.subtract(const Duration(days: 2)),
            ),
          ],
        ),
        WorkspaceGroup(
          workspacePath: '/new',
          label: 'new',
          kind: 'local',
          tasks: [
            task(
              id: '2',
              path: '/new',
              updated: now.subtract(const Duration(hours: 1)),
            ),
          ],
        ),
      ];

      final sorted = sortWorkspaceGroups(groups, TaskSortBy.updated);
      expect(sorted.first.workspacePath, '/new');
      expect(sorted.last.workspacePath, '/old');
    });
  });
}
