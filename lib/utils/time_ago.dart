/// Short human-readable "time ago" in Russian for compact list rows.
String timeAgoRu(DateTime? time) {
  if (time == null) return 'никогда';
  final diff = DateTime.now().difference(time);

  if (diff.isNegative) return 'только что';
  if (diff.inSeconds < 60) return 'только что';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин назад';
  if (diff.inHours < 24) return '${diff.inHours} ч назад';
  if (diff.inDays < 7) return '${diff.inDays} дн назад';

  final weeks = diff.inDays ~/ 7;
  if (weeks < 5) return '$weeks нед назад';

  final months = diff.inDays ~/ 30;
  if (months < 12) return '$months мес назад';

  final years = diff.inDays ~/ 365;
  return '$years г назад';
}
