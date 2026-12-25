import 'package:shared/model.dart';
import 'package:shared/time.dart';

abstract interface class ServiceRepo {
  Future<List<Service>> list(String vehicleId);

  /// Returns null if the service is missing or belongs to a different vehicle.
  Future<Service?> findById(String serviceId, {required String vehicleId});

  Future<Service> create(
    String vehicleId, {
    required String id,
    required CalendarDate date,
    required int odometer,
    String details = '',
  });

  Future<void> update(
    String serviceId, {
    required CalendarDate date,
    required int odometer,
    required String details,
  });

  Future<void> delete(String serviceId);
}
