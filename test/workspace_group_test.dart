import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';

RemoteTask task({
  required String id,
  required String path,
  String label = '',
  String kind = '',
  TaskStatus status = TaskStatus.completed,
  int updated = 0,
}) {
  return RemoteTask(
    taskId: id,
    title: 'Task $id',
    status: status,
    provider: 'x',
    workspaceLabel: label,
    workspacePath: path,
    workspaceKind: kind,
    createdAt: DateTime.fromMillisecondsSinceEpoch(updated),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(updated),
    archived: false,
  );
}

void main() {
  group('groupTasksByWorkspace', () {
    test('groups tasks by workspacePath', () {
      final groups = groupTasksByWorkspace(
        [
          task(id: '1', path: '/a', updated: 10),
          task(id: '2', path: '/b', updated: 20),
          task(id: '3', path: '/a', updated: 30),
        ],
        const [],
      );
      expect(groups, hasLength(2));
      final a = groups.firstWhere((g) => g.workspacePath == '/a');
      expect(a.taskCount, 2);
    });

    test('enriches label/kind from workspaces list', () {
      final groups = groupTasksByWorkspace(
        [task(id: '1', path: '/proj')],
        const [
          RemoteWorkspace(label: 'Proj', workspacePath: '/proj', kind: 'local'),
        ],
      );
      expect(groups.single.label, 'Proj');
      expect(groups.single.kind, 'local');
    });

    test('falls back to task metadata when workspace missing', () {
      final groups = groupTasksByWorkspace(
        [task(id: '1', path: '/p', label: 'FromTask', kind: 'remote')],
        const [],
      );
      expect(groups.single.label, 'FromTask');
      expect(groups.single.kind, 'remote');
    });

    test('running group sorts before idle groups', () {
      final groups = groupTasksByWorkspace(
        [
          task(id: '1', path: '/idle', updated: 100),
          task(id: '2', path: '/busy', status: TaskStatus.running, updated: 1),
        ],
        const [],
      );
      expect(groups.first.workspacePath, '/busy');
      expect(groups.first.hasRunning, isTrue);
    });

    test('tasks within a group sort running-first then recent', () {
      final groups = groupTasksByWorkspace(
        [
          task(id: 'old', path: '/a', updated: 10),
          task(id: 'new', path: '/a', updated: 90),
          task(id: 'run', path: '/a', status: TaskStatus.running, updated: 5),
        ],
        const [],
      );
      final ids = groups.single.tasks.map((t) => t.taskId).toList();
      expect(ids, ['run', 'new', 'old']);
    });

    test('updatedAt is the newest task time in the group', () {
      final groups = groupTasksByWorkspace(
        [
          task(id: '1', path: '/a', updated: 10),
          task(id: '2', path: '/a', updated: 50),
        ],
        const [],
      );
      expect(groups.single.updatedAt,
          DateTime.fromMillisecondsSinceEpoch(50));
    });

    test('displayLabel derives basename when unlabelled', () {
      final groups = groupTasksByWorkspace(
        [task(id: '1', path: '/Users/me/projects/cool_app')],
        const [],
      );
      expect(groups.single.displayLabel, 'cool_app');
    });

    test('empty input yields no groups', () {
      expect(groupTasksByWorkspace(const [], const []), isEmpty);
    });

    test('includes workspaces with zero tasks', () {
      final groups = groupTasksByWorkspace(
        [task(id: '1', path: '/a')],
        const [
          RemoteWorkspace(label: 'A', workspacePath: '/a', kind: 'local'),
          RemoteWorkspace(label: 'B', workspacePath: '/b', kind: 'local'),
        ],
      );
      expect(groups, hasLength(2));
      expect(
        groups.firstWhere((g) => g.workspacePath == '/b').taskCount,
        0,
      );
    });
  });
}
