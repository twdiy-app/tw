import 'package:json_api/document.dart';
import 'package:server/src/schedules/schedules_dao.dart';
import 'package:shared/api.dart';

class ScheduleResource(ScheduleRecord record) extends Resource {
  this : super(ResourceType.schedules, record.id) {
    attributes.addAll({
      'name': record.name,
      'interval_distance': record.intervalDistance,
      'interval_months': record.intervalMonths,
      'details': record.details,
      'is_archived': record.isArchived,
    });
    relationships['vehicle'] = ToOne(Identifier(ResourceType.vehicles, record.vehicleId));
  }

  static OutboundDataDocument document(ScheduleRecord record) =>
      OutboundDataDocument.resource(ScheduleResource(record));

  static OutboundDataDocument collection(Iterable<ScheduleRecord> records) =>
      OutboundDataDocument.collection(records.map(ScheduleResource.new));
}
