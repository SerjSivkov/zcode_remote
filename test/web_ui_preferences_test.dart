import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/theme/web_ui_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('web UI preferences persist reactions, notifications, performance and layout', () async {
    final prefs = await SharedPreferences.getInstance();
    final ui = WebUiPreferences(prefs);
    expect(ui.reactionsEnabled, isTrue);
    expect(ui.notificationsEnabled, isTrue);
    expect(ui.performanceMode, isFalse);
    expect(ui.compactLayout, isFalse);

    await ui.setReactions(false);
    await ui.setNotifications(false);
    await ui.setPerformanceMode(true);
    await ui.setCompactLayout(true);

    final reloaded = WebUiPreferences(prefs);
    expect(reloaded.reactionsEnabled, isFalse);
    expect(reloaded.notificationsEnabled, isFalse);
    expect(reloaded.performanceMode, isTrue);
    expect(reloaded.compactLayout, isTrue);
  });
}
