import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/models/zcode_session.dart';

void main() {
  test('safeLink strips hash but keeps all other parameters', () {
    final session = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=d_ABC123&hash=SECRET&mid=dev-1&name=MacBookPro&app_version=4.2.1',
    )!;
    expect(session.safeLink, isNot(contains('SECRET')));
    expect(session.safeLink, isNot(contains('hash=')));
    expect(session.safeLink, contains('sid=d_ABC123'));
    expect(session.safeLink, contains('name=MacBookPro'));
    expect(session.safeIdentity, contains('MacBookPro'));
    expect(session.safeIdentity, isNot(contains('SECRET')));
  });

  test('safeIdentity contains shortSid but no token', () {
    final session = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=d_1234567890ABC&hash=TOKEN&name=Mac',
    )!;
    expect(session.safeIdentity, 'Mac (d_123456…ABC)');
    expect(session.safeIdentity, isNot(contains('TOKEN')));
  });
}
