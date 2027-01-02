import 'ipc_codec.dart';
import 'models/remote_task.dart';

/// Query sent to `window-controller.listTaskList` over a workspace bridge.
///
/// Web v4.2.3 uses `workspaceScopes: 'host'` for tasks belonging to the local
/// host, which covers every local workspace exported by the desktop (the
/// `workspace-list-response` only carries the active context). `kind: 'all'`
/// includes archived tasks so the mobile UI's archived filter keeps working.
Map<String, dynamic> controllerTaskListQuery([
  Iterable<RemoteWorkspace> workspaces = const [],
]) =>
    const {
      'kind': 'all',
      'workspaceScopes': 'host',
      'sortBy': 'updated',
    };

/// Fallback query for desktops that require explicit workspace scopes.
Map<String, dynamic> controllerScopedTaskListQuery(
  Iterable<RemoteWorkspace> workspaces,
) =>
    {
      'kind': 'all',
      'workspaceScopes': workspaces
          .map((w) => <String, dynamic>{
                'workspacePath': w.workspacePath,
                if (w.workspaceIdentity != null &&
                    w.workspaceIdentity!.trim().isNotEmpty)
                  'workspaceIdentity': w.workspaceIdentity,
              })
          .toList(growable: false),
      'sortBy': 'updated',
    };

/// Parses the reply of `window-controller.listTaskList` into raw controller
/// item maps, ready for [RemoteTask.fromJson].
List<Map<String, dynamic>> parseControllerTaskList(Object? raw) {
  var value = raw;
  for (var depth = 0; depth < 3 && value is Map; depth++) {
    final map = value;
    final items = map['items'] ?? map['tasks'];
    if (items is List) {
      return items
          .whereType<Map>()
          .map(asStringKeyedMap)
          .nonNulls
          .toList(growable: false);
    }
    value = map['data'] ?? map['result'];
  }
  return const [];
}
