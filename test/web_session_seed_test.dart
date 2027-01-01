import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/zcode_auth.dart';
import 'package:zcode_remote/utils/web_session_seed.dart';

void main() {
  test('seed script writes the web 4.2.3 primary session expected by zEr', () {
    // JWT payload with user_id, no exp (CLI OAuth tokens are valid indefinitely).
    final payload = base64Url.encode(
      utf8.encode(jsonEncode({'user_id': 'user-123', 'iat': 1798730845})),
    );
    final jwt = 'eyJhbGciOiJIUzI1NiJ9.$payload.sig';
    final session = ZcodeAuthSession(
      jwt: jwt,
      displayName: 'Sergey Sivkov',
      email: 'serjsivkov@gmail.com',
    );

    final script = buildWebSessionSeedScript(session);

    expect(script, contains('oauth:browser_session'));
    expect(script, contains('zcodejwttoken'));
    expect(script, contains('oauth:active_provider'));
    expect(script, contains('oauth:zai:user_info'));

    // Extract the primary session JSON value from the generated JS statement.
    final primary = _extractJsonArg(
      script,
      "localStorage.setItem(\"oauth:browser_session\"",
    );
    final decoded = jsonDecode(jsonDecode(primary)) as Map<String, dynamic>;
    expect(decoded['version'], 1);
    expect(decoded['provider'], 'zai');
    expect(decoded['zcodeJwtToken'], jwt);
    expect(decoded['revision'], isNotEmpty);
    final user = decoded['userInfo'] as Map<String, dynamic>;
    expect(user['id'], 'user-123');
    expect(user['username'], 'Sergey Sivkov');
    expect(user['displayName'], 'Sergey Sivkov');
  });
}

String _extractJsonArg(String script, String marker) {
  final start = script.indexOf(marker);
  if (start < 0) return '';
  final open = script.indexOf(',', start + marker.length);
  final close = script.indexOf(');', open);
  // The second argument is a JSON string literal produced by jsonEncode.
  final arg = script.substring(open + 1, close);
  return arg.trim();
}
