library;

import 'dart:async';

typedef Delayed<T> = Future<T> Function(Duration, [FutureOr<T> Function()? computation]);
typedef Now = DateTime Function();

extension IsoDate on DateTime {
  String toIsoDateString() => toIso8601String().split('T').first;
}

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime? tryParseDate(Object? value) {
  if (value is! String) return null;
  final date = DateTime.tryParse(value);
  if (date == null || date.toIsoDateString() != value) return null;
  return date;
}
