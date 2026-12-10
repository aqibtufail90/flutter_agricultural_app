/// Lightweight formatting helpers (no intl dependency needed for the UI layer).
abstract final class Fmt {
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const _monthsLong = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _weekdaysLong = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// 1234567 → "1,234,567"
  static String grouped(num value) {
    final negative = value < 0;
    final digits = value.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '${negative ? '-' : ''}$buf';
  }

  /// Full currency: "Rs 482,500"
  static String rs(num value) =>
      '${value < 0 ? '-' : ''}Rs ${grouped(value.abs())}';

  /// Compact currency: "Rs 1.24M", "Rs 482K"
  static String rsCompact(num value) {
    final v = value.abs();
    final sign = value < 0 ? '-' : '';
    if (v >= 1000000) {
      return '${sign}Rs ${_trim((v / 1000000).toStringAsFixed(2))}M';
    }
    if (v >= 1000) {
      return '${sign}Rs ${_trim((v / 1000).toStringAsFixed(v >= 100000 ? 0 : 1))}K';
    }
    return '${sign}Rs ${v.round()}';
  }

  /// Axis labels: "1.2M", "450K"
  static String compact(num value) {
    final v = value.abs();
    if (v >= 1000000) return '${_trim((v / 1000000).toStringAsFixed(1))}M';
    if (v >= 1000) return '${_trim((v / 1000).toStringAsFixed(0))}K';
    return v.round().toString();
  }

  static String acres(num value) {
    final s = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
    return '$s ${value == 1 ? 'acre' : 'acres'}';
  }

  static String percent(double fraction, {int decimals = 0}) =>
      '${(fraction * 100).toStringAsFixed(decimals)}%';

  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  static String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  static String monthShort(int month) => _months[month - 1];
  static String monthLong(int month) => _monthsLong[month - 1];
  static String weekday(DateTime d) => _weekdays[d.weekday - 1];
  static String weekdayLong(DateTime d) => _weekdaysLong[d.weekday - 1];
  static String fullDate(DateTime d) =>
      '${weekdayLong(d)}, ${d.day} ${_monthsLong[d.month - 1]}';

  /// "Today", "Tomorrow", "Yesterday", or "Fri, 6 Dec".
  static String relativeDay(DateTime d, DateTime today) {
    final a = DateTime(d.year, d.month, d.day);
    final b = DateTime(today.year, today.month, today.day);
    final diff = a.difference(b).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return '${weekday(d)}, ${dayMonth(d)}';
  }

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good Morning';
    if (now.hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  static String initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'GL';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  static String firstName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'Farmer' : parts.first;
  }

  static String _trim(String s) =>
      s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
