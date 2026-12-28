import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// Chat message stamp like web: `Yesterday 05:39 PM`.
String formatMessageTimestamp(AppLocalizations l10n, DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final clock = DateFormat.jm().format(local);

  if (day == today) return clock;
  if (day == today.subtract(const Duration(days: 1))) {
    return '${l10n.timelineYesterday} $clock';
  }
  if (now.difference(local).inDays < 7) {
    return '${DateFormat.E().format(local)} $clock';
  }
  return '${DateFormat.MMMd().format(local)} $clock';
}

/// Compact work duration for "Worked for 4m 9s".
String formatWorkDuration(AppLocalizations l10n, Duration duration) {
  if (duration.inSeconds < 5) return l10n.durationFewSeconds;
  if (duration.inMinutes >= 1) {
    final seconds = duration.inSeconds % 60;
    if (seconds > 0) return '${duration.inMinutes}m ${seconds}s';
    return '${duration.inMinutes}m';
  }
  return '${duration.inSeconds}s';
}

/// Time-of-day greeting matching the web client's `chat.empty.greeting.*`.
String timeOfDayGreeting(AppLocalizations l10n, [DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour >= 0 && hour < 9) return l10n.greetingLateNight;
  if (hour >= 9 && hour < 12) return l10n.greetingMorning;
  if (hour >= 12 && hour < 14) return l10n.greetingNoon;
  if (hour >= 14 && hour < 18) return l10n.greetingAfternoon;
  if (hour >= 18 && hour < 23) return l10n.greetingEvening;
  return l10n.greetingLateNight;
}
