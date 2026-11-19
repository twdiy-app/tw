library;

import 'dart:async';

typedef Delayed<T> = Future<T> Function(Duration, [FutureOr<T> Function()? computation]);
typedef Now = DateTime Function();

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime? tryParseDate(Object? value) {
  if (value is! String) return null;
  final date = DateTime.tryParse(value);
  if (date == null || date.toIso8601String().split('T').first != value) return null;
  return date;
}
