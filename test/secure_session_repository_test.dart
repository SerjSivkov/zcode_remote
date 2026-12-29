import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/data/secure_session_repository.dart';
import 'package:zcode_remote/models/zcode_session.dart';

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values.remove(key);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('migrates legacy plain hash into secure storage and scrubs prefs', () async {
    final prefs = await SharedPreferences.getInstance();
    const link =
        'https://zcode.z.ai/remote/v4?sid=d_ABC123&hash=SECRET&mid=dev1&name=Mac';
    final legacy = ZcodeSession.tryParse(link)!;
    await prefs.setString('zcode_sessions_v1', ZcodeSession.encodeList([legacy]));
    final secure = _MemorySecureStorage();
    final repo = SecureSessionRepository(prefs, secure: secure);

    final loaded = await repo.load();
    expect(loaded, hasLength(1));
    expect(loaded.single.hash, 'SECRET');
    expect(prefs.getString('zcode_sessions_v1'), isNot(contains('SECRET')));
    expect(secure.values.values, contains('SECRET'));
  });

  test('stores new session hash only in secure storage', () async {
    final prefs = await SharedPreferences.getInstance();
    final secure = _MemorySecureStorage();
    final repo = SecureSessionRepository(prefs, secure: secure);
    final session = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=d_XYZ&hash=TOKEN&name=Mac',
    )!;
    await repo.save([session]);
    expect(prefs.getString('zcode_sessions_v1'), isNot(contains('TOKEN')));
    expect((await repo.load()).single.hash, 'TOKEN');
    await repo.delete(session.sid);
    expect((await repo.load()).single.hash, isEmpty);
  });
}
