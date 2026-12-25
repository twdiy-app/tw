import 'package:app/app/create_conflict.dart';
import 'package:app/data/backend_service_repo.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:flutter_test/flutter_test.dart';
import 'package:http_interop/http_interop.dart' as http;
import 'package:json_api/client.dart' show RequestFailure, Response;
import 'package:mocktail/mocktail.dart';
import 'package:shared/api.dart';

class _MockTwApiClient extends Mock implements TwApiClient;

void main() {
  final service = samples.santaFeOilService;
  late TwApiClient client;
  late BackendServiceRepo repo;

  setUp(() {
    client = _MockTwApiClient();
    repo = BackendServiceRepo(client);
  });

  group('findById', () {
    Future<Service> fetchService() => client.fetchService(service.id);

    test('returns the service for its vehicle', () async {
      when(fetchService).thenAnswer((_) async => service);

      expect(await repo.findById(service.id, vehicleId: service.vehicleId), service);
    });

    test('returns null for a different vehicle', () async {
      when(fetchService).thenAnswer((_) async => service);

      expect(await repo.findById(service.id, vehicleId: samples.fourRunner.id), isNull);
    });

    test('returns null for HTTP 404', () async {
      when(fetchService).thenThrow(_failure(404));

      expect(await repo.findById(service.id, vehicleId: service.vehicleId), isNull);
    });

    test('propagates HTTP 503', () async {
      final failure = _failure(503);
      when(fetchService).thenThrow(failure);

      await expectLater(repo.findById(service.id, vehicleId: service.vehicleId), throwsA(failure));
    });
  });

  for (final status in [409, 503]) {
    test('sends the draft and vehicle IDs and handles HTTP $status', () async {
      final failure = _failure(status);
      when(
        () => client.createService(
          service.vehicleId,
          id: service.id,
          date: service.date,
          odometer: service.odometer,
        ),
      ).thenThrow(failure);

      await expectLater(
        repo.create(
          service.vehicleId,
          id: service.id,
          date: service.date,
          odometer: service.odometer,
        ),
        throwsA(status == 409 ? isA<CreateConflict>() : failure),
      );
    });
  }
}

RequestFailure _failure(int status) =>
    RequestFailure(Response(http.Response(status, .empty(), .new()), null));
