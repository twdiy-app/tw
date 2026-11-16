import 'package:json_api/document.dart';
import 'package:shared/api.dart';
import 'package:server/src/vehicles/vehicles_dao.dart';

class VehicleResource(VehicleRecord record) extends Resource {
  this : super(ResourceType.vehicles, record.id) {
    attributes.addAll({
      'name': record.name,
      'mileage_unit': record.mileageUnit.name,
      'manufacture_date': record.manufactureDate.toIso8601String().split('T').first,
    });
  }
}
