import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/l10n/app_localizations_en.dart';
import 'package:zcode_remote/utils/message_timestamp.dart';

void main() {
  final l10n = AppLocalizationsEn();

  test('timeOfDayGreeting follows web morning/noon/afternoon/evening/lateNight buckets', () {
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 2)), l10n.greetingLateNight);
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 10)), l10n.greetingMorning);
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 13)), l10n.greetingNoon);
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 16)), l10n.greetingAfternoon);
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 20)), l10n.greetingEvening);
    expect(timeOfDayGreeting(l10n, DateTime(2026, 1, 1, 23)), l10n.greetingLateNight);
  });
}
