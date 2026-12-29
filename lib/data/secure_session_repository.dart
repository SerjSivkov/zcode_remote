import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/zcode_session.dart';

/// Persists session metadata in [SharedPreferences] and access-token `hash`
/// values in OS-protected storage (Keychain / Android Keystore).
///
/// On first launch, any plain `hash` values from the legacy `zcode_sessions_v1`
/// JSON are migrated into secure storage and scrubbed from plain preferences.
class SecureSessionRepository {
  SecureSessionRepository(this._prefs, {FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const _storageKey = 'zcode_sessions_v1';
  static const _migratedKey = 'zcode_sessions_secure_migrated_v1';
  static const _hashPrefix = 'zcode_hash_';

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> migrate() async {
    if (_prefs.getBool(_migratedKey) == true) return;
    final raw = _prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            final sid = item['sid']?.toString();
            final hash = item['hash']?.toString();
            if (sid == null || hash == null || hash.isEmpty) continue;
            await _secure.write(key: '$_hashPrefix$sid', value: hash);
            item.remove('hash');
            item['url'] = ZcodeSession.fromJson({...item, 'hash': hash}).safeLink;
          }
          await _prefs.setString(_storageKey, jsonEncode(decoded));
        }
      } catch (_) {
        // Corrupt legacy payload — start clean.
      }
    }
    await _prefs.setBool(_migratedKey, true);
  }

  Future<List<ZcodeSession>> load() async {
    await migrate();
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final result = <ZcodeSession>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final sid = item['sid']?.toString();
        if (sid == null) continue;
        final hash = await _secure.read(key: '$_hashPrefix$sid') ?? '';
        result.add(
          ZcodeSession.fromJson({...item, 'hash': hash}),
        );
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  Future<void> save(List<ZcodeSession> sessions) async {
    await migrate();
    final plain = <Map<String, dynamic>>[];
    for (final session in sessions) {
      final json = session.toJson()
        ..remove('hash')
        ..['url'] = session.safeLink;
      plain.add(json);
      if (session.hash.isNotEmpty) {
        await _secure.write(
          key: '$_hashPrefix${session.sid}',
          value: session.hash,
        );
      } else {
        await _secure.delete(key: '$_hashPrefix${session.sid}');
      }
    }
    await _prefs.setString(_storageKey, jsonEncode(plain));
  }

  Future<void> delete(String sid) async {
    await _secure.delete(key: '$_hashPrefix$sid');
  }
}
