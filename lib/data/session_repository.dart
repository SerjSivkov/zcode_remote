import 'package:shared_preferences/shared_preferences.dart';

import '../models/zcode_session.dart';

/// Persists the list of saved zcode sessions in [SharedPreferences].
class SessionRepository {
  SessionRepository(this._prefs);

  static const _storageKey = 'zcode_sessions_v1';

  final SharedPreferences _prefs;

  List<ZcodeSession> load() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return ZcodeSession.decodeList(raw);
    } catch (_) {
      // Corrupt payload — start clean rather than crash on launch.
      return const [];
    }
  }

  Future<void> save(List<ZcodeSession> sessions) async {
    await _prefs.setString(_storageKey, ZcodeSession.encodeList(sessions));
  }
}
