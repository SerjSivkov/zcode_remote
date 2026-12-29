import '../models/zcode_session.dart';

/// Pure helpers for searching, filtering, grouping and exporting sessions.
class SessionOrganization {
  static List<ZcodeSession> filter({
    required List<ZcodeSession> sessions,
    required String query,
    bool showArchived = false,
    String? deviceGroup,
  }) {
    final q = query.trim().toLowerCase();
    return sessions.where((s) {
      if (s.archived && !showArchived) return false;
      if (deviceGroup != null && s.deviceGroupKey != deviceGroup) return false;
      if (q.isEmpty) return true;
      return s.displayName.toLowerCase().contains(q) ||
          s.deviceId.toLowerCase().contains(q) ||
          s.sid.toLowerCase().contains(q) ||
          (s.label ?? '').toLowerCase().contains(q);
    }).toList();
  }

  static Map<String, List<ZcodeSession>> groupByDevice(
    List<ZcodeSession> sessions,
  ) {
    final groups = <String, List<ZcodeSession>>{};
    for (final session in sessions) {
      groups
          .putIfAbsent(session.deviceGroupKey, () => [])
          .add(session);
    }
    return groups;
  }

  /// Sessions sharing `mid` but with a different `sid` (same device, new link).
  static List<ZcodeSession> duplicatesForDevice(
    List<ZcodeSession> sessions,
    ZcodeSession candidate,
  ) =>
      sessions
          .where(
            (s) =>
                s.deviceGroupKey == candidate.deviceGroupKey &&
                s.sid != candidate.sid,
          )
          .toList();

  static String encodeExport(List<ZcodeSession> sessions) =>
      ZcodeSession.encodeList(sessions);

  static List<ZcodeSession> decodeImport(String raw) =>
      ZcodeSession.decodeList(raw);
}
