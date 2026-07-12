/// Compact "Updated Nh / Nd" label matching zcode web remote control.
String updatedLabel(DateTime? time) {
  final age = compactAgeLabel(time);
  if (age == '—') return 'Updated —';
  if (age == 'just now') return 'Updated just now';
  return 'Updated $age';
}

/// Short age like `3d` / `7h` used inside expanded task rows.
String compactAgeLabel(DateTime? time) {
  if (time == null) return '—';
  final diff = DateTime.now().difference(time);
  if (diff.isNegative || diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 30) return '${diff.inDays}d';
  final months = diff.inDays ~/ 30;
  if (months < 12) return '${months}mo';
  return '${diff.inDays ~/ 365}y';
}
