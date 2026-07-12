import '../l10n/app_localizations.dart';

/// Compact "Updated Nh / Nd" label matching zcode web remote control.
String updatedLabel(AppLocalizations l10n, DateTime? time) {
  final age = compactAgeLabel(l10n, time);
  if (age == l10n.ageUnknown) return l10n.updatedUnknown;
  if (age == l10n.ageJustNow) return l10n.updatedJustNow;
  return l10n.updatedAge(age);
}

/// Short age like `3d` / `7h` used inside expanded task rows.
String compactAgeLabel(AppLocalizations l10n, DateTime? time) {
  if (time == null) return l10n.ageUnknown;
  final diff = DateTime.now().difference(time);
  if (diff.isNegative || diff.inSeconds < 60) return l10n.ageJustNow;
  if (diff.inMinutes < 60) return l10n.ageMinutes(diff.inMinutes);
  if (diff.inHours < 24) return l10n.ageHours(diff.inHours);
  if (diff.inDays < 30) return l10n.ageDays(diff.inDays);
  final months = diff.inDays ~/ 30;
  if (months < 12) return l10n.ageMonths(months);
  return l10n.ageYears(diff.inDays ~/ 365);
}
