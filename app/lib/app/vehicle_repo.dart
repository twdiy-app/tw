import 'package:shared/model.dart';

abstract interface class VehicleRepo {
  Future<List<Vehicle>> list();

  Future<void> create({
    required String id,
    required String name,
    required DateTime manufactureDate,
    required MileageUnit mileageUnit,
  });

  Future<void> update(
    String id, {
    required String name,
    required DateTime manufactureDate,
    MileageUnit? mileageUnit,
  });

  Future<void> delete(String id);
}

final class const VehicleCreateConflict() implements Exception;
