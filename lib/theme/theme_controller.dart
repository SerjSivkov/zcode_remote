import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'zai_colors.dart';

/// Theme preference matching zcode web remote (`system` / `dark` / `light`).
enum ThemePreference { system, dark, light }

/// Persists and broadcasts the app theme preference.
class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs);

  static const storageKey = 'zcode-theme';

  final SharedPreferences _prefs;
  ThemePreference _preference = ThemePreference.dark;

  ThemePreference get preference => _preference;

  static ThemeController create(SharedPreferences prefs) {
    final controller = ThemeController(prefs);
    controller._load();
    return controller;
  }

  void _load() {
    final raw = _prefs.getString(storageKey);
    _preference = switch (raw) {
      'system' => ThemePreference.system,
      'light' || 'zai-light' => ThemePreference.light,
      'dark' || 'zai-dark' => ThemePreference.dark,
      _ => ThemePreference.dark,
    };
  }

  Future<void> setPreference(ThemePreference value) async {
    if (_preference == value) return;
    _preference = value;
    await _prefs.setString(
      storageKey,
      switch (value) {
        ThemePreference.system => 'system',
        ThemePreference.dark => 'dark',
        ThemePreference.light => 'light',
      },
    );
    notifyListeners();
  }

  ThemeMode get themeMode => switch (_preference) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.dark => ThemeMode.dark,
        ThemePreference.light => ThemeMode.light,
      };

  ThemeData themeFor(Brightness platformBrightness) {
    final resolved = switch (_preference) {
      ThemePreference.system => platformBrightness,
      ThemePreference.dark => Brightness.dark,
      ThemePreference.light => Brightness.light,
    };
    return resolved == Brightness.dark
        ? ZaiColors.darkTheme()
        : ZaiColors.lightTheme();
  }
}
