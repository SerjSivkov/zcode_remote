import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../l10n/app_localizations.dart';
import '../relay/task_notifications.dart';
import '../theme/web_ui_preferences.dart';

/// Local push notifications for task status transitions (web
/// `task-notification` / `notification.permissionRequired`).
class TaskPushNotifications {
  TaskPushNotifications(this._locale);

  final AppLocalizations _locale;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: darwin),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    _initialized = true;
  }

  Future<void> show(
    TaskNotification notification, {
    bool enabled = true,
  }) async {
    if (!enabled || !_initialized || kIsWeb) return;
    final title = switch (notification.kind) {
      TaskNotificationKind.completed => _locale.taskStatusDone,
      TaskNotificationKind.failed => _locale.taskStatusError,
      TaskNotificationKind.permissionRequired =>
        _locale.chatPermissionRequired,
      TaskNotificationKind.inputRequired => _locale.chatInputRequired,
    };
    final body = notification.body ?? notification.title;
    await _plugin.show(
      notification.taskId.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'zcode_tasks',
          'ZCode tasks',
          channelDescription: 'Task status and permission notifications',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: notification.taskId,
    );
  }
}
