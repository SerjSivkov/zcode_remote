import 'dart:convert';

import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zcode_remote/relay/zcode_auth.dart';

class _FlakyClient extends http.BaseClient {
  _FlakyClient(this.failuresBeforeSuccess);

  int failuresBeforeSuccess;
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls += 1;
    if (calls <= failuresBeforeSuccess) {
      throw SocketException('Failed host lookup: zcode.z.ai');
    }
    final body = jsonEncode({
      'code': 0,
      'msg': '',
      'data': {
        'status': 'ready',
        'token': 'jwt-token',
        'user': {'name': 'Test User'},
      },
    });
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  test('waitForLogin retries transient DNS failures until flow completes', () async {
    final client = _FlakyClient(3);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final auth = ZcodeAuthService(
      client: client,
      prefs: prefs,
      pollInterval: const Duration(milliseconds: 1),
      pollTimeout: const Duration(seconds: 5),
    );

    final session = await auth.waitForLogin(
      host: 'zcode.z.ai',
      flowId: 'flow-123',
      pollToken: 'poll-token',
    );

    expect(session.jwt, 'jwt-token');
    expect(client.calls, 4);
    expect(prefs.getString('zcode_jwt'), 'jwt-token');
  });
}
