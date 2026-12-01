import 'package:intl/intl.dart';

import '../../features/catalog/data/catalog_models.dart';

/// Formatting helpers. Times from the API are UTC and shown in the device's
/// local time zone.
abstract final class Fmt {
  static final _day = DateFormat('EEE, d MMM');
  static final _dayYear = DateFormat('EEE, d MMM y');
  static final _time = DateFormat('h:mm a');
  static final _dateLong = DateFormat('d MMMM y');
  static final _weekday = DateFormat('EEE');
  static final _dayNum = DateFormat('d');
  static final _month = DateFormat('MMM');

  /// ₹1,25,000 or ₹299.50 (amount in paise).
  static String money(int paise, [String currency = 'INR']) =>
      Money(amount: paise, currency: currency).formatted;

  /// "Mon, 12 Oct" (year added when not the current year).
  static String day(DateTime t, {DateTime? now}) {
    final local = t.toLocal();
    return local.year == (now ?? DateTime.now()).year ? _day.format(local) : _dayYear.format(local);
  }

  /// "4:30 PM".
  static String time(DateTime t) => _time.format(t.toLocal());

  /// "Mon, 12 Oct · 4:30 PM".
  static String dayTime(DateTime t, {DateTime? now}) => '${day(t, now: now)} · ${time(t)}';

  /// "4:30 – 5:00 PM".
  static String timeRange(DateTime start, DateTime end) {
    final from = time(start);
    final to = time(end);
    // Drop the first AM/PM when both times share it: "4:30 – 5:00 PM".
    return _samePeriod(start, end) ? '${from.substring(0, from.length - 3)} – $to' : '$from – $to';
  }

  static bool _samePeriod(DateTime a, DateTime b) =>
      (a.toLocal().hour < 12) == (b.toLocal().hour < 12);

  /// "12 October 2026".
  static String dateLong(DateTime t) => _dateLong.format(t.toLocal());

  static String weekday(DateTime t) => _weekday.format(t);
  static String dayNumber(DateTime t) => _dayNum.format(t);
  static String month(DateTime t) => _month.format(t);

  /// "Today", "Tomorrow" or the day.
  static String relativeDay(DateTime t, {required DateTime now}) {
    final a = DateTime(t.toLocal().year, t.toLocal().month, t.toLocal().day);
    final b = DateTime(now.year, now.month, now.day);
    return switch (a.difference(b).inDays) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => day(t, now: now),
    };
  }

  /// "in 3 h 20 min", "in 2 days", "now".
  static String until(DateTime t, {required DateTime now}) {
    final d = t.difference(now);
    if (d.inMinutes < 1) return 'now';
    if (d.inMinutes < 60) return 'in ${d.inMinutes} min';
    if (d.inHours < 24) {
      final m = d.inMinutes % 60;
      return m == 0 ? 'in ${d.inHours} h' : 'in ${d.inHours} h $m min';
    }
    final days = (d.inHours / 24).round();
    return 'in $days day${days == 1 ? '' : 's'}';
  }

  /// "14:59" countdown for short timers.
  static String countdown(Duration d) {
    final s = d.isNegative ? 0 : d.inSeconds;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// "30 min", "1 h", "1 h 30 min".
  static String duration(int minutes) {
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// "5 years" / "1 year".
  static String years(int n) => '$n year${n == 1 ? '' : 's'}';

  /// "4.6" for averages.
  static String rating(num average) => average.toStringAsFixed(1);

  /// Calendar date in YYYY-MM-DD for API query parameters.
  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
