import 'package:json_api/document.dart';
import 'package:shared/api.dart';
import 'package:shared/time.dart';
import 'package:test/test.dart';

void main() {
  group('Vehicle odometer parsing', () {
    late Resource resource;

    setUp(() {
      resource = Resource(ResourceType.vehicles, 'vehicle-id')
        ..attributes.addAll({
          'name': 'Civic',
          'manufacture_date': '2020-05-01',
          'mileage_unit': 'mi',
        });
    });

    test('preserves the reading and its calendar date', () {
      resource.attributes['odometer'] = {'value': 0, 'date': '2024-01-15'};

      final odometer = resource.toVehicle().odometer!;
      expect(odometer.value, 0);
      expect(odometer.date, CalendarDate(2024, 1, 15));
    });

    test('allows an omitted or null reading', () {
      expect(resource.toVehicle().odometer, isNull);

      resource.attributes['odometer'] = null;
      expect(resource.toVehicle().odometer, isNull);
    });

    test('rejects malformed readings', () {
      for (final reading in [
        150,
        {'value': 150},
        {'value': '150', 'date': '2024-01-15'},
        {'value': -1, 'date': '2024-01-15'},
        {'value': 150, 'date': '2024-02-30'},
        {'value': 150, 'date': '2024-01-15T00:00:00Z'},
      ]) {
        resource.attributes['odometer'] = reading;
        expect(resource.toVehicle, throwsFormatException, reason: '$reading');
      }
    });
  });
}
