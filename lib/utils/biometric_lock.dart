import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      return await _auth.authenticate(
        localizedReason: '$title — $subtitle',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
