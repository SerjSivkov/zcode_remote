import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App language preference: follow system or force en / ru / zh.
enum LocalePreference { system, en, ru, zh }

/// Persists and broadcasts the app locale preference.
class LocaleController extends ChangeNotifier {
  LocaleController(this._prefs);

  static const storageKey = 'zcode-locale';

  final SharedPreferences _prefs;
  LocalePreference _preference = LocalePreference.system;

  LocalePreference get preference => _preference;

  static const supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
    Locale('zh'),
  ];

  static LocaleController create(SharedPreferences prefs) {
    final controller = LocaleController(prefs);
    controller._load();
    return controller;
  }

  void _load() {
    final raw = _prefs.getString(storageKey);
    _preference = switch (raw) {
      'en' => LocalePreference.en,
      'ru' => LocalePreference.ru,
      'zh' => LocalePreference.zh,
      'system' || null => LocalePreference.system,
      _ => LocalePreference.system,
    };
  }

  Future<void> setPreference(LocalePreference value) async {
    if (_preference == value) return;
    _preference = value;
    await _prefs.setString(
      storageKey,
      switch (value) {
        LocalePreference.system => 'system',
        LocalePreference.en => 'en',
        LocalePreference.ru => 'ru',
        LocalePreference.zh => 'zh',
      },
    );
    notifyListeners();
  }

  /// Resolved locale for [MaterialApp.locale], or null to follow the platform.
  Locale? get locale => switch (_preference) {
        LocalePreference.system => null,
        LocalePreference.en => const Locale('en'),
        LocalePreference.ru => const Locale('ru'),
        LocalePreference.zh => const Locale('zh'),
      };

  /// Locale resolution: prefer an exact match among supported locales,
  /// then language-only, then English.
  static Locale resolve(
    Locale? device,
    Iterable<Locale> supported,
  ) {
    if (device == null) return const Locale('en');
    for (final locale in supported) {
      if (locale.languageCode == device.languageCode) return locale;
    }
    return const Locale('en');
  }
}
