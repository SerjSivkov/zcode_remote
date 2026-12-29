import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences for chat font scaling and Material You dynamic colors.
class DisplayPreferences extends ChangeNotifier {
  DisplayPreferences(this._prefs)
      : _chatFontScale = _readScale(_prefs.getString(_fontScaleKey)),
        _dynamicColors = _prefs.getBool(_dynamicColorsKey) ?? false;

  static const _fontScaleKey = 'zcode_chat_font_scale';
  static const _dynamicColorsKey = 'zcode_dynamic_colors';
  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.35;

  final SharedPreferences _prefs;
  double _chatFontScale;
  bool _dynamicColors;

  double get chatFontScale => _chatFontScale;
  bool get dynamicColors => _dynamicColors;

  static double _readScale(String? raw) {
    final value = double.tryParse(raw ?? '');
    if (value == null) return 1.0;
    return value.clamp(minFontScale, maxFontScale);
  }

  Future<void> setChatFontScale(double value) async {
    final clamped = value.clamp(minFontScale, maxFontScale);
    if (clamped == _chatFontScale) return;
    _chatFontScale = clamped;
    await _prefs.setString(_fontScaleKey, clamped.toStringAsFixed(2));
    notifyListeners();
  }

  Future<void> setDynamicColors(bool enabled) async {
    if (enabled == _dynamicColors) return;
    _dynamicColors = enabled;
    await _prefs.setBool(_dynamicColorsKey, enabled);
    notifyListeners();
  }

  /// Applies [scale] to a base chat font size.
  double chatFont(double base) => base * _chatFontScale;

  /// Merge dynamic Material You color scheme into ZaiColors base theme when
  /// enabled by the user (Android 12+ / iOS 17+).
  ThemeData applyDynamicColors(ThemeData base, ColorScheme? dynamicScheme) {
    if (!_dynamicColors || dynamicScheme == null) return base;
    return base.copyWith(
      colorScheme: dynamicScheme,
      scaffoldBackgroundColor: dynamicScheme.surface,
    );
  }
}
