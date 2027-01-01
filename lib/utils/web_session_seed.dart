import 'dart:convert';

import '../relay/zcode_auth.dart';

/// Builds JavaScript that seeds the ZCode web 4.2.3 `localStorage` session
/// from a JWT already obtained by the native CLI OAuth flow.
///
/// Web `zEr.readPrimarySession()` requires:
///   - `oauth:browser_session` JSON with `version: 1`, `provider`, non-empty
///     `zcodeJwtToken`, `revision`, and `userInfo` with `id`/`username`/
///     `displayName`;
///   - `Sr()` checks the JWT `exp` claim; tokens without `exp` are treated as
///     valid, so a CLI OAuth JWT works as-is.
/// After seeding, the embedded web client runs its own battle-tested OAuth +
/// ws2 connection instead of showing the "Sign In To Continue" gate.
String buildWebSessionSeedScript(ZcodeAuthSession session) {
  final claims = _decodeJwtClaims(session.jwt);
  final userId = claims?['user_id']?.toString() ??
      claims?['sub']?.toString() ??
      '';
  final name = session.displayName?.trim().isNotEmpty == true
      ? session.displayName!.trim()
      : (session.email?.trim().isNotEmpty == true
          ? session.email!.trim()
          : userId);
  final userInfo = {
    'id': userId,
    'username': name,
    'displayName': name,
    if (session.email != null && session.email!.isNotEmpty)
      'email': session.email,
  };
  final primarySession = {
    'version': 1,
    'provider': 'zai',
    'zcodeJwtToken': session.jwt,
    'userInfo': userInfo,
    'revision': 'mobile-${DateTime.now().microsecondsSinceEpoch}',
  };
  final legacyUserInfo = {
    'user_id': userId,
    'name': name,
    if (session.email != null && session.email!.isNotEmpty)
      'email': session.email,
  };
  return 'try{'
      'localStorage.setItem(${jsonEncode('oauth:browser_session')},${jsonEncode(jsonEncode(primarySession))});'
      'localStorage.setItem(${jsonEncode('zcodejwttoken')},${jsonEncode(session.jwt)});'
      'localStorage.setItem(${jsonEncode('oauth:active_provider')},${jsonEncode('zai')});'
      'localStorage.setItem(${jsonEncode('oauth:zai:user_info')},${jsonEncode(jsonEncode(legacyUserInfo))});'
      '}catch(e){}';
}

Map<String, dynamic>? _decodeJwtClaims(String jwt) {
  final parts = jwt.split('.');
  if (parts.length < 2) return null;
  try {
    var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
    payload = payload.padRight(
      ((payload.length + 3) ~/ 4) * 4,
      '=',
    );
    final decoded = utf8.decode(base64.decode(payload));
    final json = jsonDecode(decoded);
    return json is Map<String, dynamic> ? json : null;
  } catch (_) {
    return null;
  }
}
