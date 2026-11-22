import 'package:json_api/document.dart';
import 'package:server/src/schedules/schedules_dao.dart';
import 'package:server/src/services/service_resource.dart';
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
    final lastService = record.lastService;
    relationships['last_service'] = ToOne(
      lastService == null ? null : Identifier(ResourceType.services, lastService.id),
    );
  }

  static OutboundDataDocument document(ScheduleRecord record) {
    final document = OutboundDataDocument.resource(ScheduleResource(record));
    final service = record.lastService;
    if (service != null) {
      document.included.add(ServiceResource(service));
    }
    return document;
  }

  static OutboundDataDocument collection(Iterable<ScheduleRecord> records) {
    final document = OutboundDataDocument.collection(records.map(ScheduleResource.new));
    final includedIds = <String>{};
    for (final record in records) {
      final service = record.lastService;
      if (service != null && includedIds.add(service.id)) {
        document.included.add(ServiceResource(service));
      }
    }
    return document;
  }
}
