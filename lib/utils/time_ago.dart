import '../l10n/app_localizations.dart';

/// Short human-readable relative time for compact list rows.
String timeAgo(AppLocalizations l10n, DateTime? time) {
  if (time == null) return l10n.timeAgoNever;
  final diff = DateTime.now().difference(time);

  if (diff.isNegative) return l10n.timeAgoJustNow;
  if (diff.inSeconds < 60) return l10n.timeAgoJustNow;
  if (diff.inMinutes < 60) return l10n.timeAgoMinutes(diff.inMinutes);
  if (diff.inHours < 24) return l10n.timeAgoHours(diff.inHours);
  if (diff.inDays < 7) return l10n.timeAgoDays(diff.inDays);

  final weeks = diff.inDays ~/ 7;
  if (weeks < 5) return l10n.timeAgoWeeks(weeks);

  final months = diff.inDays ~/ 30;
  if (months < 12) return l10n.timeAgoMonths(months);

  final years = diff.inDays ~/ 365;
  return l10n.timeAgoYears(years);
}
