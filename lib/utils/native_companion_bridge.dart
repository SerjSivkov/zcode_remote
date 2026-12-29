import 'dart:io';

import 'package:flutter/services.dart';

/// Bridge to Android home-screen widget and Wear OS companion (Data Layer).
///
/// On iOS / unsupported platforms calls are no-ops; the Flutter UI keeps
/// working without native companion modules.
class NativeCompanionBridge {
  NativeCompanionBridge({MethodChannel? widgetChannel, MethodChannel? wearChannel})
      : _widgetChannel = widgetChannel ??
            (Platform.isAndroid
                ? const MethodChannel('ai.zcode.zcode_remote/widget')
                : null),
        _wearChannel = wearChannel ??
            (Platform.isAndroid
                ? const MethodChannel('ai.zcode.zcode_remote/wear')
                : null);

  final MethodChannel? _widgetChannel;
  final MethodChannel? _wearChannel;

  /// Pushes a compact task summary to the home screen widget.
  Future<void> updateWidget(String summary) async {
    try {
      await _widgetChannel?.invokeMethod('updateSummary', {'summary': summary});
    } on PlatformException {
      // Widget not available.
    }
  }

  /// Pushes the active task status to the paired Wear OS watch.
  Future<void> updateWearStatus({
    required String taskTitle,
    required String status,
  }) async {
    try {
      await _wearChannel?.invokeMethod('updateStatus', {
        'taskTitle': taskTitle,
        'status': status,
      });
    } on PlatformException {
      // No paired watch.
    }
  }
}
