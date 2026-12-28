import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../relay/models/remote_task.dart';

/// Caches the last `workspace-list` snapshot on disk per session `sid` so
/// the Live screen can show cached tasks immediately while the relay connects.
///
/// Entries are bounded to the most recent [maxEntries] sessions and stored in
/// [SharedPreferences] (no secrets — only task/workspace metadata).
class SnapshotCache {
  SnapshotCache(this._prefs, {this.maxEntries = 8});

  static const _storageKey = 'zcode_live_snapshot_cache_v1';

  final SharedPreferences _prefs;
  final int maxEntries;

  WorkspaceListSnapshot? load(String sid) {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final entry = decoded[sid];
      if (entry is! Map<String, dynamic>) return null;
      final snapshot = entry['snapshot'];
      if (snapshot is! Map<String, dynamic>) return null;
      return WorkspaceListSnapshot.fromResult(snapshot);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String sid, WorkspaceListSnapshot snapshot) async {
    final raw = _prefs.getString(_storageKey);
    Map<String, dynamic> store = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) store = Map.from(decoded);
      } catch (_) {
        store = {};
      }
    }
    store[sid] = {
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'snapshot': {
        'activeTaskId': snapshot.activeTaskId,
        'activeWorkspaceKey': snapshot.activeWorkspaceKey,
        'tasks': snapshot.tasks.map(_taskToJson).toList(),
        'workspaces': snapshot.workspaces
            .map(
              (w) => {
                'label': w.label,
                'workspacePath': w.workspacePath,
                'kind': w.kind,
                'workspaceIdentity': w.workspaceIdentity,
              },
            )
            .toList(),
      },
    };
    if (store.length > maxEntries) {
      final sorted = store.entries.toList()
        ..sort((a, b) {
          final ta = (a.value as Map)['savedAt'] as int? ?? 0;
          final tb = (b.value as Map)['savedAt'] as int? ?? 0;
          return tb.compareTo(ta);
        });
      store = Map.fromEntries(sorted.take(maxEntries));
    }
    await _prefs.setString(_storageKey, jsonEncode(store));
  }

  Future<void> clear(String sid) async {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      decoded.remove(sid);
      await _prefs.setString(_storageKey, jsonEncode(decoded));
    } catch (_) {
      // Ignore corrupt cache on delete.
    }
  }

  static Map<String, dynamic> _taskToJson(RemoteTask t) => {
        'taskId': t.taskId,
        'title': t.title,
        'displayStatus': _statusToString(t.status),
        'provider': t.provider,
        'workspaceLabel': t.workspaceLabel,
        'workspacePath': t.workspacePath,
        'workspaceKind': t.workspaceKind,
        'createdAt': t.createdAt?.millisecondsSinceEpoch,
        'updatedAt': t.updatedAt?.millisecondsSinceEpoch,
        'archived': t.archived,
        'pinned': t.pinned,
        'unread': t.unread,
      };

  static String _statusToString(TaskStatus status) => switch (status) {
        TaskStatus.running => 'running',
        TaskStatus.completed => 'completed',
        TaskStatus.error => 'error',
        TaskStatus.unknown => 'unknown',
      };
}
