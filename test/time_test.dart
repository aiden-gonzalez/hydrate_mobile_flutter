import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/utils/time.dart';

void main() {
  final now = DateTime(2026, 12, 3, 12);
  int before(Duration duration) => now.subtract(duration).millisecondsSinceEpoch;

  test('timeAgo says how long ago, then the date after a month', () {
    expect(timeAgo(before(const Duration(seconds: 30)), now: now), 'just now');
    expect(timeAgo(before(const Duration(minutes: 1)), now: now), '1 minute ago');
    expect(timeAgo(before(const Duration(minutes: 45)), now: now), '45 minutes ago');
    expect(timeAgo(before(const Duration(hours: 5)), now: now), '5 hours ago');
    expect(timeAgo(before(const Duration(days: 1)), now: now), '1 day ago');
    expect(timeAgo(before(const Duration(days: 29)), now: now), '29 days ago');
    expect(timeAgo(DateTime(2026, 10, 1, 12).millisecondsSinceEpoch, now: now), 'Oct 1, 2026');
  });
}
