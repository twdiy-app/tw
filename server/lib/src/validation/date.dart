import 'package:shared/time.dart';

DateTime? parseDate(Object? value, {Clock clock = const Clock(), int maxDaysInFuture = 30}) {
  final date = tryParseDate(value);
  if (date == null) return null;
  final today = clock.now();
  final latest = DateTime(today.year, today.month, today.day + maxDaysInFuture);
  return date.isAfter(latest) ? null : date;
}
