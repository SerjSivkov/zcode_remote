import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opt-in crash / analytics collector (no third-party SDK, no secrets).
///
/// Events are stored in a bounded ring buffer in memory; crash reports are
/// captured via [FlutterError.onError] and [PlatformDispatcher.onError] only
/// when the user opts in. Nothing is sent automatically — reports can be
/// exported from the About dialog or attached to a GitHub issue.
class DiagnosticsCollector extends ChangeNotifier {
  DiagnosticsCollector(this._prefs)
      : _telemetryEnabled = _prefs.getBool(_telemetryKey) ?? false,
        _crashEnabled = _prefs.getBool(_crashKey) ?? false;

  static const _telemetryKey = 'zcode_optin_telemetry';
  static const _crashKey = 'zcode_optin_crash_reporting';
  static const _maxEvents = 200;

  final SharedPreferences _prefs;
  final List<Map<String, Object?>> _events = [];
  bool _telemetryEnabled;
  bool _crashEnabled;
  bool _installed = false;

  bool get telemetryEnabled => _telemetryEnabled;
  bool get crashReportingEnabled => _crashEnabled;
  List<Map<String, Object?>> get events => List.unmodifiable(_events);

  Future<void> setTelemetryEnabled(bool enabled) async {
    _telemetryEnabled = enabled;
    await _prefs.setBool(_telemetryKey, enabled);
    notifyListeners();
  }

  Future<void> setCrashReportingEnabled(bool enabled) async {
    _crashEnabled = enabled;
    await _prefs.setBool(_crashKey, enabled);
    notifyListeners();
    if (enabled) installHandlers();
  }

  void record(String event, [Map<String, Object?> fields = const {}]) {
    if (!_telemetryEnabled && !_crashEnabled) return;
    final safe = Map<String, Object?>.from(fields);
    for (final key in [
      'hash',
      'proof',
      'url',
      'token',
      'password',
      'session.url',
    ]) {
      safe.remove(key);
    }
    _events.add({
      'at': DateTime.now().toIso8601String(),
      'event': event,
      ...safe,
    });
    if (_events.length > _maxEvents) {
      _events.removeRange(0, _events.length - _maxEvents);
    }
  }

  void installHandlers() {
    if (_installed || !_crashEnabled) return;
    _installed = true;
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      record('flutter_error', {
        'library': details.library,
        'context': details.context?.toString() ?? '',
        'exception': details.exceptionAsString(),
      });
      previous?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      record('platform_error', {
        'exception': error.toString(),
        'stack': stack.toString().split('\n').take(8).join('\n'),
      });
      return true;
    };
  }

  String exportReport() => _events.map((e) => e.toString()).join('\n');
}
