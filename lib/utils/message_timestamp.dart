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
