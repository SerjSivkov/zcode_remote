import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Extra web-style display/behavior settings: reactions, notification toggles,
/// performance mode and chat layout (compact / stacked).
class WebUiPreferences extends ChangeNotifier {
  WebUiPreferences(this._prefs)
      : _reactions = _prefs.getBool(_reactionsKey) ?? true,
        _notifications = _prefs.getBool(_notificationsKey) ?? true,
        _performanceMode = _prefs.getBool(_performanceKey) ?? false,
        _compactLayout = _prefs.getBool(_compactKey) ?? false;

  static const _reactionsKey = 'zcode_ui_reactions';
  static const _notificationsKey = 'zcode_ui_notifications';
  static const _performanceKey = 'zcode_ui_performance';
  static const _compactKey = 'zcode_ui_compact_layout';

  final SharedPreferences _prefs;
  bool _reactions;
  bool _notifications;
  bool _performanceMode;
  bool _compactLayout;

  bool get reactionsEnabled => _reactions;
  bool get notificationsEnabled => _notifications;
  bool get performanceMode => _performanceMode;
  bool get compactLayout => _compactLayout;

  Future<void> setReactions(bool value) async {
    _reactions = value;
    await _prefs.setBool(_reactionsKey, value);
    notifyListeners();
  }

  Future<void> setNotifications(bool value) async {
    _notifications = value;
    await _prefs.setBool(_notificationsKey, value);
    notifyListeners();
  }

  Future<void> setPerformanceMode(bool value) async {
    _performanceMode = value;
    await _prefs.setBool(_performanceKey, value);
    notifyListeners();
  }

  Future<void> setCompactLayout(bool value) async {
    _compactLayout = value;
    await _prefs.setBool(_compactKey, value);
    notifyListeners();
  }

  void Function()? onChanged;
  void notify() => onChanged?.call();
}
