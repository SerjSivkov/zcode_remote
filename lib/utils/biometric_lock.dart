import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reason surfaced when the device has no usable fingerprint / biometrics.
class BiometricUnavailableException implements Exception {
  const BiometricUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Optional biometric app lock (local_auth), off by default.
class BiometricLock {
  BiometricLock(this._prefs, {LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  static const _storageKey = 'zcode_biometric_lock_v1';

  final SharedPreferences _prefs;
  final LocalAuthentication _auth;

  bool get enabled => _prefs.getBool(_storageKey) ?? false;

  Future<bool> isAvailable() async {
    try {
      return await _auth.canCheckBiometrics &&
          await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool value) async =>
      _prefs.setBool(_storageKey, value);

  Future<bool> authenticate({
    String title = 'Unlock ZCode Remote',
    String subtitle = 'Authenticate to access your remote sessions',
  }) async {
    if (!enabled) return true;
    try {
      final enrolled = await _auth.getAvailableBiometrics();
      if (enrolled.isEmpty) {
        throw const BiometricUnavailableException(
          'No fingerprint enrolled on this device. Add a fingerprint in Android Settings.',
        );
      }
      return await _auth.authenticate(
        localizedReason: '$title — $subtitle',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          sensitiveTransaction: false,
        ),
      );
    } on BiometricUnavailableException {
      rethrow;
    } catch (e) {
      throw BiometricUnavailableException('Biometric unlock failed: $e');
    }
  }
}
