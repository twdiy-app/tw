import 'package:server/src/validation/date.dart';
import 'package:shared/time.dart';
import 'package:test/test.dart';

void main() {
  test('the seven-day allowance uses calendar days across month boundaries', () {
    final clock = ClockMock(DateTime(2026, 10, 28, 23, 30));
    expect(parseDate('2026-11-04', clock: clock, maxDaysInFuture: 7), DateTime(2026, 11, 4));
    expect(parseDate('2026-11-05', clock: clock, maxDaysInFuture: 7), isNull);
  });
}
