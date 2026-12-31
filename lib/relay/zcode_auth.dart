import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Exception thrown by [ZcodeAuthService] with a stable reason code.
class ZcodeAuthException implements Exception {
  const ZcodeAuthException(this.reason, [this.message = '']);

  final String reason;
  final String message;

  @override
  String toString() => message.isEmpty ? 'ZcodeAuthException($reason)' : 'ZcodeAuthException($reason): $message';
}

/// Result of a completed CLI-style OAuth login.
class ZcodeAuthSession {
  const ZcodeAuthSession({
    required this.jwt,
    this.displayName,
    this.email,
  });

  final String jwt;
  final String? displayName;
  final String? email;

  Map<String, dynamic> toJson() => {
        'jwt': jwt,
        'displayName': displayName,
        'email': email,
      };

  factory ZcodeAuthSession.fromJson(Map<String, dynamic> json) => ZcodeAuthSession(
        jwt: json['jwt'] as String? ?? '',
        displayName: json['displayName'] as String?,
        email: json['email'] as String?,
      );
}

/// OAuth + relay token service matching ZCode web remote v4.2.3.
///
/// Web flow (from `index-QiYtVwPk.js` / `media-preview-CYWxhjHk.js`):
///  1. `POST /api/v1/oauth/cli/init` with `Authorization: Bearer <64-hex pollToken>`
///     and `{"provider": "zai"}` → `flow_id`, `authorize_url`, `poll_interval_sec`.
///  2. Open `authorize_url` in the system browser (redirect_uri is the web callback).
///  3. Poll `GET /api/v1/oauth/cli/poll/<flowId>` with the same Bearer pollToken
///     until `status == "ready"` → `token` (ZCode JWT).
///  4. Exchange JWT for a short-lived relay token:
///     `POST /api/v1/remote/token` with `Authorization: Bearer <jwt>`, body
///     `{"role": "terminal"}` → `code == 0`, `data.token`.
///  5. Connect `wss://<host>/api/v1/remote/ws2?token=<relayToken>&mid=<mid>`.
class ZcodeAuthService {
  ZcodeAuthService({
    http.Client? client,
    FlutterSecureStorage? storage,
    SharedPreferences? prefs,
    this.random,
    this.pollInterval = const Duration(seconds: 2),
    this.pollTimeout = const Duration(minutes: 10),
  })  : client = client ?? http.Client(),
        storage = storage ?? const FlutterSecureStorage(),
        _prefs = prefs; // ignore: prefer_initializing_formals

  final http.Client client;
  final FlutterSecureStorage storage;
  final Random? random;
  final Duration pollInterval;
  final Duration pollTimeout;
  SharedPreferences? _prefs;

  /// Lazily resolves SharedPreferences so callers don't have to pass it.
  Future<SharedPreferences?> get prefs async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
    return _prefs;
  }

  static const _jwtKey = 'zcode_jwt';
  static const _sessionKey = 'zcode_auth_session';
  static const _provider = 'zai';

  String _hex(int bytes) {
    final rng = random ?? Random.secure();
    return List<int>.generate(bytes, (_) => rng.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Uri _uri(String host, String path) => Uri(
        scheme: 'https',
        host: host,
        path: path,
      );

  /// Starts an OAuth flow and returns the URL to open in the browser.
  ///
  /// Call [waitForLogin] with the returned [flowId] and [pollToken] after
  /// launching the URL.
  Future<({String flowId, String pollToken, String authorizeUrl})> startLogin(
    String host,
  ) async {
    final pollToken = _hex(32);
    final response = await client.post(
      _uri(host, '/api/v1/oauth/cli/init'),
      headers: {
        'Authorization': 'Bearer $pollToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'provider': _provider}),
    );
    if (response.statusCode != 200) {
      throw ZcodeAuthException('relay-unavailable', 'OAuth init HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['code'] != 0 || decoded['data'] is! Map<String, dynamic>) {
      throw ZcodeAuthException('relay-unavailable', decoded['msg']?.toString() ?? 'invalid OAuth init');
    }
    final data = decoded['data'] as Map<String, dynamic>;
    final flowId = (data['flow_id'] ?? data['flowId']) as String?;
    final authorizeUrl = (data['authorize_url'] ?? data['authorizeUrl']) as String?;
    if (flowId == null || flowId.isEmpty || authorizeUrl == null || authorizeUrl.isEmpty) {
      throw ZcodeAuthException('relay-unavailable', 'OAuth init missing flow_id/authorize_url');
    }
    return (flowId: flowId, pollToken: pollToken, authorizeUrl: authorizeUrl);
  }

  /// Polls the OAuth flow until the user completes login in the browser.
  Future<ZcodeAuthSession> waitForLogin({
    required String host,
    required String flowId,
    required String pollToken,
    Duration? interval,
  }) async {
    final deadline = DateTime.now().add(pollTimeout);
    final wait = interval ?? pollInterval;
    while (DateTime.now().isBefore(deadline)) {
      final http.Response response;
      try {
        response = await client.get(
          _uri(host, '/api/v1/oauth/cli/poll/$flowId'),
          headers: {'Authorization': 'Bearer $pollToken'},
        ).timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('[oauth] poll error: $e');
        // Android can briefly lose DNS right after returning from the browser;
        // retry until the OAuth flow's own deadline instead of failing once.
        await Future<void>.delayed(wait);
        continue;
      }
      if (response.statusCode == 401) {
        throw const ZcodeAuthException('auth-required');
      }
      if (response.statusCode != 200) {
        throw ZcodeAuthException('relay-unavailable', 'OAuth poll HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (decoded['code'] != 0 || decoded['data'] is! Map<String, dynamic>) {
        throw ZcodeAuthException('relay-unavailable', decoded['msg']?.toString() ?? 'invalid OAuth poll');
      }
      final data = decoded['data'] as Map<String, dynamic>;
      final status = data['status']?.toString();
      if (status == 'ready') {
        final jwt = data['token'] as String?;
        if (jwt == null || jwt.isEmpty) {
          throw const ZcodeAuthException('relay-unavailable', 'OAuth poll missing token');
        }
        final user = data['user'] as Map<String, dynamic>?;
        final session = ZcodeAuthSession(
          jwt: jwt,
          displayName: user?['name']?.toString(),
          email: user?['email']?.toString(),
        );
        debugPrint('[oauth] ready tokenLen=${jwt.length}');
        await saveSession(session);
        return session;
      }
      if (status == 'pending') {
        await Future<void>.delayed(wait);
        continue;
      }
      throw ZcodeAuthException('auth-required', 'OAuth status: $status');
    }
    throw const ZcodeAuthException('login-timeout', 'OAuth login timed out');
  }

  /// Exchanges the ZCode JWT for a short-lived relay token for `ws2`.
  Future<String> relayToken(String host, String jwt) async {
    final response = await client.post(
      _uri(host, '/api/v1/remote/token'),
      headers: {
        'Authorization': 'Bearer $jwt',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'role': 'terminal'}),
    );
    if (response.statusCode == 401) {
      throw const ZcodeAuthException('auth-required');
    }
    if (response.statusCode != 200) {
      throw ZcodeAuthException('relay-unavailable', 'Relay token HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['code'] != 0 || decoded['data'] is! Map<String, dynamic>) {
      throw ZcodeAuthException('relay-unavailable', decoded['msg']?.toString() ?? 'invalid relay token');
    }
    final token = (decoded['data'] as Map<String, dynamic>)['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const ZcodeAuthException('relay-unavailable', 'Relay token missing');
    }
    return token;
  }

  Future<String?> _readToken(String key) async {
    final p = await prefs;
    return p?.getString(key) ?? await storage.read(key: key);
  }


  Future<ZcodeAuthSession?> loadSession() async {
    final raw = await _readToken(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final session = ZcodeAuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return session.jwt.isNotEmpty ? session : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(ZcodeAuthSession session) async {
    final p = await prefs;
    await p?.setString(_jwtKey, session.jwt);
    await p?.setString(_sessionKey, jsonEncode(session.toJson()));
    try {
      await storage.write(key: _jwtKey, value: session.jwt);
      await storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));
    } catch (_) {}
  }

  Future<void> clearSession() async {
    try {
      await storage.delete(key: _jwtKey);
      await storage.delete(key: _sessionKey);
    } catch (_) {}
    final p = await prefs;
    await p?.remove(_jwtKey);
    await p?.remove(_sessionKey);
  }
}
