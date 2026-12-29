import 'dart:convert';

import 'package:equatable/equatable.dart';

/// A parsed zcode remote-session link.
///
/// A link looks like:
/// https://zcode.z.ai/remote/v3?sid=...&hash=...&t=...&mid=...&name=...&app_version=...
///
/// Sessions are identified by [sid]. When a fresh link is pasted for a session
/// that already exists, its access token ([hash] + [issuedAt]) is refreshed
/// while the local history and label are preserved.
class ZcodeSession extends Equatable {
  const ZcodeSession({
    required this.sid,
    required this.url,
    required this.deviceName,
    required this.deviceId,
    required this.appVersion,
    required this.hash,
    required this.issuedAt,
    required this.addedAt,
    required this.lastOpenedAt,
    this.label,
    this.archived = false,
  });

  /// Session id (`sid`) — stable identity of the remote session.
  final String sid;

  /// Full original link, opened as-is in the WebView.
  final String url;

  /// Device name from the `name` param (e.g. `MacBookPro`).
  final String deviceName;

  /// Device id from the `mid` param (UUID).
  final String deviceId;

  /// zcode app version from the `app_version` param.
  final String appVersion;

  /// Access-token hash from the `hash` param.
  final String hash;

  /// When the token was issued (from the `t` param, epoch millis). The token
  /// is short-lived, so this drives the "may be expired" hint in the UI.
  final DateTime? issuedAt;

  /// When the session was first saved locally.
  final DateTime addedAt;

  /// When the session was last opened in the viewer.
  final DateTime? lastOpenedAt;

  /// Optional user-defined label overriding [deviceName] in lists.
  final String? label;

  /// Archived sessions are hidden from the main list by default.
  final bool archived;

  /// Approximate remaining token lifetime based on [issuedAt] (24h TTL hint).
  Duration? get ttlRemaining {
    final issued = issuedAt;
    if (issued == null) return null;
    final remaining = const Duration(hours: 24) - DateTime.now().difference(issued);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Stable device grouping key (`mid` when available, else `deviceName`).
  String get deviceGroupKey =>
      deviceId.isNotEmpty ? deviceId : deviceName;

  /// Display title: user [label] if set, otherwise the device name.
  String get displayName =>
      (label != null && label!.trim().isNotEmpty) ? label!.trim() : deviceName;

  /// Short, readable form of the session id for dense list rows.
  String get shortSid =>
      sid.length <= 12 ? sid : '${sid.substring(0, 8)}…${sid.substring(sid.length - 3)}';

  /// Heuristic for a likely-expired token. zcode tokens are short-lived; we
  /// treat anything older than 24h as probably stale. This is only a hint —
  /// the real source of truth is whether the page loads.
  bool get isLikelyExpired {
    final issued = issuedAt;
    if (issued == null) return false;
    return DateTime.now().difference(issued) > const Duration(hours: 24);
  }

  /// Full link with the secret `hash` removed — safe for copy/share.
  String get safeLink {
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    final params = Map<String, String>.from(uri.queryParameters);
    params.remove('hash');
    return uri.replace(queryParameters: params).toString();
  }

  /// Short identity string without any token material.
  String get safeIdentity => '$displayName ($shortSid)';

  /// Parse a raw zcode remote link into a session.  /// Parse a raw zcode remote link into a session.
  ///
  /// Returns `null` when the input is not a valid link with a `sid`.
  static ZcodeSession? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return null;

    final params = uri.queryParameters;
    final sid = params['sid'];
    if (sid == null || sid.isEmpty) return null;

    DateTime? issuedAt;
    final tRaw = params['t'];
    if (tRaw != null) {
      final tMillis = int.tryParse(tRaw);
      if (tMillis != null) {
        issuedAt = DateTime.fromMillisecondsSinceEpoch(tMillis);
      }
    }

    final now = DateTime.now();
    return ZcodeSession(
      sid: sid,
      url: trimmed,
      deviceName: params['name'] ?? 'Unknown device',
      deviceId: params['mid'] ?? '',
      appVersion: params['app_version'] ?? '',
      hash: params['hash'] ?? '',
      issuedAt: issuedAt,
      addedAt: now,
      lastOpenedAt: null,
      label: null,
    );
  }

  /// Merge a freshly parsed link into an existing saved session.
  ///
  /// Keeps [addedAt], [label] and identity, but refreshes the token-bearing
  /// fields ([url], [hash], [issuedAt]) and updatable metadata.
  ZcodeSession refreshedFrom(ZcodeSession fresh) {
    return copyWith(
      url: fresh.url,
      hash: fresh.hash,
      issuedAt: fresh.issuedAt,
      deviceName: fresh.deviceName,
      deviceId: fresh.deviceId,
      appVersion: fresh.appVersion,
    );
  }

  ZcodeSession copyWith({
    String? url,
    String? deviceName,
    String? deviceId,
    String? appVersion,
    String? hash,
    DateTime? issuedAt,
    DateTime? lastOpenedAt,
    Object? label = _sentinel,
    bool? archived,
  }) {
    return ZcodeSession(
      sid: sid,
      url: url ?? this.url,
      deviceName: deviceName ?? this.deviceName,
      deviceId: deviceId ?? this.deviceId,
      appVersion: appVersion ?? this.appVersion,
      hash: hash ?? this.hash,
      issuedAt: issuedAt ?? this.issuedAt,
      addedAt: addedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      label: label == _sentinel ? this.label : label as String?,
      archived: archived ?? this.archived,
    );
  }

  Map<String, dynamic> toJson() => {
        'sid': sid,
        'url': url,
        'deviceName': deviceName,
        'deviceId': deviceId,
        'appVersion': appVersion,
        'hash': hash,
        'issuedAt': issuedAt?.millisecondsSinceEpoch,
        'addedAt': addedAt.millisecondsSinceEpoch,
        'lastOpenedAt': lastOpenedAt?.millisecondsSinceEpoch,
        'label': label,
        'archived': archived,
      };

  static ZcodeSession fromJson(Map<String, dynamic> json) {
    DateTime? fromMillis(Object? v) =>
        v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;

    return ZcodeSession(
      sid: json['sid'] as String,
      url: json['url'] as String,
      deviceName: json['deviceName'] as String? ?? 'Unknown device',
      deviceId: json['deviceId'] as String? ?? '',
      appVersion: json['appVersion'] as String? ?? '',
      hash: json['hash'] as String? ?? '',
      issuedAt: fromMillis(json['issuedAt']),
      addedAt: fromMillis(json['addedAt']) ?? DateTime.now(),
      lastOpenedAt: fromMillis(json['lastOpenedAt']),
      label: json['label'] as String?,
      archived: json['archived'] == true,
    );
  }

  static String encodeList(List<ZcodeSession> sessions) =>
      jsonEncode(sessions.map((s) => s.toJson()).toList());

  static List<ZcodeSession> decodeList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ZcodeSession.fromJson)
        .toList();
  }

  @override
  List<Object?> get props => [
        sid,
        url,
        deviceName,
        deviceId,
        appVersion,
        hash,
        issuedAt,
        addedAt,
        lastOpenedAt,
        label,
        archived,
      ];
}

const Object _sentinel = Object();
