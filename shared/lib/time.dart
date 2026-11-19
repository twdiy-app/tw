library;

import 'dart:async';

typedef Delayed<T> = Future<T> Function(Duration, [FutureOr<T> Function()? computation]);

class const Clock() {
  DateTime now() => DateTime.now();
}

class ClockMock(var DateTime nowValue) extends Clock {
  @override
  DateTime now() => nowValue;
}

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime? tryParseDate(Object? value) {
  if (value is! String) return null;
  final date = DateTime.tryParse(value);
  if (date == null || date.toIso8601String().split('T').first != value) return null;
  return date;
}
