import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/data/snapshot_cache.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('saves and loads a snapshot for a session sid', () async {
    final prefs = await SharedPreferences.getInstance();
    final cache = SnapshotCache(prefs);
    final snapshot = WorkspaceListSnapshot(
      activeTaskId: 't1',
      activeWorkspaceKey: '/ws',
      tasks: [
        RemoteTask.fromJson({
          'taskId': 't1',
          'title': 'Fix bug',
          'displayStatus': 'running',
          'workspacePath': '/ws',
          'createdAt': 1700000000000,
          'updatedAt': 1700000001000,
          'archived': false,
          'pinned': true,
        }),
      ],
      workspaces: [
        RemoteWorkspace.fromJson({
          'label': 'zcode_remote',
          'workspacePath': '/ws',
          'kind': 'local',
        }),
      ],
    );

    expect(cache.load('sid_1'), isNull);
    await cache.save('sid_1', snapshot);
    final loaded = cache.load('sid_1');
    expect(loaded, isNotNull);
    expect(loaded!.tasks, hasLength(1));
    expect(loaded.tasks.single.taskId, 't1');
    expect(loaded.tasks.single.status, TaskStatus.running);
    expect(loaded.tasks.single.pinned, isTrue);
    expect(loaded.workspaces.single.workspacePath, '/ws');
    expect(cache.load('sid_other'), isNull);
  });

  test('prunes old entries beyond maxEntries and supports clear', () async {
    final prefs = await SharedPreferences.getInstance();
    final cache = SnapshotCache(prefs, maxEntries: 2);
    final empty = WorkspaceListSnapshot(
      activeTaskId: null,
      activeWorkspaceKey: null,
      tasks: const [],
      workspaces: const [],
    );
    await cache.save('s1', empty);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await cache.save('s2', empty);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await cache.save('s3', empty);
    expect(cache.load('s3'), isNotNull);
    expect(cache.load('s2'), isNotNull);
    expect(cache.load('s1'), isNull);
    await cache.clear('s3');
    expect(cache.load('s3'), isNull);
  });
}
