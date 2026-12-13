/// "5m ago", "3h ago", "2d ago", or the date after a month. '' when unknown.
String timeAgo(Object? iso, {DateTime? now}) {
  final at = DateTime.tryParse((iso ?? '').toString());
  if (at == null) return '';
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  return at.toIso8601String().substring(0, 10);
}
