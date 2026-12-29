import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/theme/display_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('chat font scale clamps to [0.85, 1.35] and persists', () async {
    final prefs = await SharedPreferences.getInstance();
    final display = DisplayPreferences(prefs);
    expect(display.chatFontScale, 1.0);
    expect(display.chatFont(13), 13.0);

    await display.setChatFontScale(10.0);
    expect(display.chatFontScale, DisplayPreferences.maxFontScale);
    expect(display.chatFont(10), closeTo(13.5, 0.01));

    await display.setChatFontScale(0.1);
    expect(display.chatFontScale, DisplayPreferences.minFontScale);
    expect(
      DisplayPreferences(prefs).chatFontScale,
      DisplayPreferences.minFontScale,
    );
  });

  test('dynamic colors toggle persists', () async {
    final prefs = await SharedPreferences.getInstance();
    final display = DisplayPreferences(prefs);
    expect(display.dynamicColors, isFalse);
    await display.setDynamicColors(true);
    expect(DisplayPreferences(prefs).dynamicColors, isTrue);
  });
}
