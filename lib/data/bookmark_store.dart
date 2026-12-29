import 'package:shared_preferences/shared_preferences.dart';

/// Persists bookmarks on important chat messages / tool calls per task.
class BookmarkStore {
  BookmarkStore(this._prefs);

  static const _storageKey = 'zcode_chat_bookmarks_v1';

  final SharedPreferences _prefs;

  Map<String, List<String>> _loadAll() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = raw;
      // Simple line format: "<taskId>\u0000<messageId>" to avoid JSON typing issues.
      final result = <String, List<String>>{};
      for (final line in decoded.split('\n')) {
        if (line.isEmpty) continue;
        final parts = line.split('\u0000');
        if (parts.length != 2) continue;
        result.putIfAbsent(parts[0], () => []).add(parts[1]);
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  List<String> load(String taskId) => _loadAll()[taskId] ?? const [];

  bool isBookmarked(String taskId, String messageId) =>
      load(taskId).contains(messageId);

  Future<void> toggle(String taskId, String messageId) async {
    final all = _loadAll();
    final items = all.putIfAbsent(taskId, () => []);
    if (items.contains(messageId)) {
      items.remove(messageId);
    } else {
      items.add(messageId);
    }
    final lines = all.entries
        .expand((e) => e.value.map((id) => '${e.key}\u0000$id'))
        .join('\n');
    await _prefs.setString(_storageKey, lines);
  }
}
