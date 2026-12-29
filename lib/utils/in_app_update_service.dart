import 'dart:io';

import 'package:in_app_update/in_app_update.dart';

/// Google Play In-App Update helper (flexible flow).
///
/// On iOS / non-Play builds the app continues to use the GitHub Releases
/// update checker in [UpdateChecker].
class InAppUpdateService {
  Future<AppUpdateInfo?> check() async {
    if (!Platform.isAndroid) return null;
    try {
      final info = await InAppUpdate.checkForUpdate();
      return info.updateAvailability == UpdateAvailability.updateAvailable
          ? info
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> startFlexibleUpdate() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await InAppUpdate.startFlexibleUpdate();
      return result == AppUpdateResult.success;
    } catch (_) {
      return false;
    }
  }

  Future<void> completeFlexibleUpdate() async {
    if (!Platform.isAndroid) return;
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } catch (_) {
      // Ignore — will be offered again on next launch.
    }
  }
}
