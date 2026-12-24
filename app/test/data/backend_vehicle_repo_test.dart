import 'package:app/app/create_conflict.dart';
import 'package:app/data/backend_vehicle_repo.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:flutter_test/flutter_test.dart';
import 'package:http_interop/http_interop.dart' as http;
import 'package:json_api/client.dart' show RequestFailure, Response;
import 'package:mocktail/mocktail.dart';
import 'package:shared/api.dart';

class _MockTwApiClient extends Mock implements TwApiClient;

void main() {
  final vehicle = samples.fourRunner;
  late TwApiClient client;
  late BackendVehicleRepo repo;

  Future<Vehicle> fetchVehicle() => client.fetchVehicle(vehicle.id);

  setUp(() {
    client = _MockTwApiClient();
    repo = BackendVehicleRepo(client);
  });

  test('findById returns the requested vehicle', () async {
    when(fetchVehicle).thenAnswer((_) async => vehicle);

    expect(await repo.findById(vehicle.id), vehicle);
  });

  test('findById returns null for HTTP 404', () async {
    when(fetchVehicle).thenThrow(_failure(404));

    expect(await repo.findById(vehicle.id), isNull);
  });

  test('findById propagates HTTP 503', () async {
    final failure = _failure(503);
    when(fetchVehicle).thenThrow(failure);

    await expectLater(repo.findById(vehicle.id), throwsA(failure));
  });

  for (final status in [409, 503]) {
    test('sends the draft ID and handles HTTP $status', () async {
      final failure = _failure(status);
      when(
        () => client.createVehicle(
          id: vehicle.id,
          name: vehicle.name,
          manufactureDate: vehicle.manufactureDate,
          mileageUnit: vehicle.mileageUnit,
        ),
      ).thenThrow(failure);

      await expectLater(
        repo.create(
          id: vehicle.id,
          name: vehicle.name,
          manufactureDate: vehicle.manufactureDate,
          mileageUnit: vehicle.mileageUnit,
        ),
        throwsA(status == 409 ? isA<CreateConflict>() : failure),
      );
    });
  }
}

RequestFailure _failure(int status) =>
    RequestFailure(Response(http.Response(status, .empty(), .new()), null));
