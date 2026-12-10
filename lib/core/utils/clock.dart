/// The current time for the whole app. Tests can pin [now]; the app always
/// uses the device clock.
abstract final class Clock {
  static DateTime Function() now = DateTime.now;

  /// Today at midnight, local time.
  static DateTime get today {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
