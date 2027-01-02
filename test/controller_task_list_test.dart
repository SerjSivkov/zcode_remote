import 'package:flutter_test/flutter_test.dart';

import 'package:zcode_remote/relay/controller_task_list.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';
import 'package:zcode_remote/relay/rpc_dictionary.dart';

void main() {
  test('window-controller channel is registered', () {
    expect(RpcChannels.windowController, 'window-controller');
  });

  test('listTaskList query uses host scope for all local workspaces', () {
    expect(controllerTaskListQuery(), {
      'kind': 'all',
      'workspaceScopes': 'host',
      'sortBy': 'updated',
    });
  });

  test('scoped query includes workspace paths and identities', () {
    final query = controllerScopedTaskListQuery([
      const RemoteWorkspace(
        label: 'zcode_remote',
        workspacePath: '/tmp/zcode_remote',
        kind: 'local',
        workspaceIdentity: 'identity-1',
      ),
    ]);
    expect(query['workspaceScopes'], [
      {
        'workspacePath': '/tmp/zcode_remote',
        'workspaceIdentity': 'identity-1',
      },
    ]);
  });

  test('parses controller listTaskList items and maps task fields', () {
    final items = parseControllerTaskList({
      'items': [
        {
          'address': {
            'workspacePath': '/Users/test/project',
            'taskId': 'task-1',
          },
          'meta': {
            'taskId': 'task-1',
            'title': 'Review architecture',
            'status': 'running',
            'provider': 'glm',
            'createdAt': 1700000000000,
            'updatedAt': 1700000100000,
            'unreadAt': 1700000100000,
          },
          'membership': {'pinned': true, 'archived': false, 'active': true},
          'sourceAvailability': 'online',
          'liveStatus': 'running',
        },
      ],
      'total': 1,
      'hasMore': false,
    });
    expect(items, hasLength(1));
    final task = RemoteTask.fromJson(items.single);
    expect(task.taskId, 'task-1');
    expect(task.title, 'Review architecture');
    expect(task.status, TaskStatus.running);
    expect(task.provider, 'glm');
    expect(task.workspacePath, '/Users/test/project');
    expect(task.workspaceLabel, 'project');
    expect(task.pinned, isTrue);
    expect(task.unread, isTrue);
    expect(task.archived, isFalse);
  });

  test('snapshot keeps controller tasks across workspace-list polls', () {
    final snap = WorkspaceListSnapshot.fromResult({
      'activeWorkspaceKey': '/Users/test/project',
      'workspaces': [
        {
          'label': 'project',
          'workspacePath': '/Users/test/project',
          'kind': 'local',
        },
      ],
    });
    expect(snap.tasks, isEmpty);
    expect(snap.controllerItems, isNotNull);
    final merged = snap.withControllerItems([
      {
        'taskId': 'task-2',
        'title': 'Fix bug',
        'workspacePath': '/Users/test/project',
        'status': 'completed',
      },
    ]);
    expect(merged.tasks, hasLength(1));
    expect(merged.tasks.single.title, 'Fix bug');
    expect(groupTasksByWorkspace(merged.tasks, merged.workspaces).single.taskCount,
        1);
  });
}
