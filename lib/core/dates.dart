import 'package:intl/intl.dart';

class AppDates {
  static final DateFormat _display = DateFormat('dd MMM yyyy', 'en_US');
  static final DateFormat _short = DateFormat('dd MMM', 'en_US');
  static final DateFormat _month = DateFormat('MMMM yyyy', 'en_US');
  static final DateFormat _bucket = DateFormat('MMM d', 'en_US');
  static final DateFormat _iso = DateFormat('yyyy-MM-dd');

  static String display(DateTime date) => _display.format(date);
  static String short(DateTime date) => _short.format(date);
  static String month(DateTime date) => _month.format(date);
  static String bucket(DateTime date) => _bucket.format(date);
  static String iso(DateTime date) => _iso.format(date);

  static DateTime parseIso(String value) => _iso.parse(value);

  static DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);

  static DateTime firstOfMonth(DateTime value) => DateTime(value.year, value.month);

  static DateTime lastOfMonth(DateTime value) =>
      DateTime(value.year, value.month + 1, 0);

  static DateTime firstOfYear(DateTime value) => DateTime(value.year);

  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int daysBetween(DateTime from, DateTime to) =>
      day(to).difference(day(from)).inDays;

  static DateTime mondayOf(DateTime value) =>
      day(value).subtract(Duration(days: day(value).weekday - 1));

  static DateTime addDays(DateTime value, int days) =>
      day(value).add(Duration(days: days));
}
