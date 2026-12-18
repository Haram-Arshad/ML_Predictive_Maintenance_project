/// If pumps/pump-1 was not updated for this long, the data is treated as stale.
const Duration staleAfter = Duration(seconds: 20);

String _two(int n) => n.toString().padLeft(2, '0');

/// [utc] = true for replayed sensor times (shown as stored, no phone timezone shift).
String formatDateTime(DateTime? dt, {bool utc = false}) {
  if (dt == null) return '-';
  final d = utc ? dt.toUtc() : dt.toLocal();
  return '${d.year}-${_two(d.month)}-${_two(d.day)} '
      '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
}

/// "04-12 10:38": compact replay time for chart labels (shown as stored).
String formatShortTime(DateTime? dt) {
  if (dt == null) return '-';
  final d = dt.toUtc();
  return '${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

String formatDuration(Duration? d) {
  if (d == null) return '-';
  final days = d.inDays;
  final hours = d.inHours % 24;
  final minutes = d.inMinutes % 60;
  final seconds = d.inSeconds % 60;
  if (days > 0) return '${days}d ${hours}h ${minutes}m';
  if (d.inHours > 0) return '${d.inHours}h ${minutes}m';
  if (d.inMinutes > 0) return '${d.inMinutes}m ${seconds}s';
  return '${d.inSeconds}s';
}

/// "just now", "12s ago", "5m ago", "3h ago", "4d ago"
String formatAge(Duration d) {
  if (d.isNegative || d.inSeconds < 2) return 'just now';
  if (d.inSeconds < 60) return '${d.inSeconds}s ago';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

String formatNumber(double? v, {int digits = 4}) =>
    v == null ? '-' : v.toStringAsFixed(digits);