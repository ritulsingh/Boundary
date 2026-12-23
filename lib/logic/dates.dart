/// Local calendar helpers. Days are built from y/m/d so DST never shifts them.
DateTime startOfDay(DateTime t, [int addDays = 0]) =>
    DateTime(t.year, t.month, t.day + addDays);

String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}';

/// Whole calendar days from [from] to the "YYYY-MM-DD" date [to].
int daysUntil(DateTime from, String to) {
  final d = DateTime.parse(to);
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}

/// Current and best run of consecutive days. Today not being done yet does not
/// break the current streak.
({int current, int best}) streaks(Set<String> activeDays, DateTime now) {
  var current = 0;
  var offset = activeDays.contains(dayKey(now)) ? 0 : -1;
  while (activeDays.contains(dayKey(startOfDay(now, offset)))) {
    current++;
    offset--;
  }
  var best = 0;
  for (final day in activeDays) {
    final d = DateTime.parse(day);
    if (activeDays.contains(dayKey(startOfDay(d, -1)))) continue;
    var length = 1;
    while (activeDays.contains(dayKey(startOfDay(d, length)))) {
      length++;
    }
    if (length > best) best = length;
  }
  return (current: current, best: best);
}
