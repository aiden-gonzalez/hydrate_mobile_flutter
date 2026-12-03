// "just now", "5 minutes ago", "3 days ago", or the date for anything over a month old
String timeAgo(int epochMillis, {DateTime? now}) {
  final time = DateTime.fromMillisecondsSinceEpoch(epochMillis);
  final elapsed = (now ?? DateTime.now()).difference(time);

  String ago(int count, String unit) => "$count $unit${count == 1 ? '' : 's'} ago";

  if (elapsed.inMinutes < 1) return "just now";
  if (elapsed.inHours < 1) return ago(elapsed.inMinutes, "minute");
  if (elapsed.inDays < 1) return ago(elapsed.inHours, "hour");
  if (elapsed.inDays < 30) return ago(elapsed.inDays, "day");
  return formatDate(epochMillis);
}

const _months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

// e.g. "Nov 3, 2026"
String formatDate(int epochMillis) {
  final time = DateTime.fromMillisecondsSinceEpoch(epochMillis);
  return "${_months[time.month - 1]} ${time.day}, ${time.year}";
}
