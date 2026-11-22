import 'package:postgres/postgres.dart';
import 'package:server/src/db/database.dart';
import 'package:server/src/db/duplicate_id.dart';
import 'package:server/src/services/services_dao.dart';
import 'package:shared/time.dart';

class SchedulesDAO(final Database _database, {final Now _now = DateTime.now}) {
  static String _selectWithLastService(String source) =>
      '''
SELECT schedule.*, last_service.id AS last_service_id, last_service.date AS last_service_date,
       last_service.odometer AS last_service_odometer, last_service.details AS last_service_details
FROM $source AS schedule
LEFT JOIN LATERAL (
    SELECT service.id, service.date, service.odometer, service.details
    FROM service_operations AS operation
    JOIN services AS service ON service.id = operation.service_id
    WHERE operation.schedule_id = schedule.id
    ORDER BY service.date DESC, service.odometer DESC, service.created_at DESC, service.id DESC
    LIMIT 1
) AS last_service ON TRUE
''';

  Future<ScheduleRecord?> create({
    required String id,
    required String vehicleId,
    required String name,
    required int? intervalDistance,
    required int? intervalMonths,
    required String details,
    bool isArchived = false,
  }) async {
    final Result rows;
    try {
      rows = await _database.execute(
        Sql.named('''
INSERT INTO schedules (id, vehicle_id, name, interval_distance, interval_months, details, is_archived, created_at, updated_at)
SELECT @id:uuid, id, @name:text, @interval_distance:int4, @interval_months:int4, @details:text, @is_archived:boolean, @now:timestamp, @now:timestamp
FROM vehicles
WHERE id = @vehicle_id:uuid
RETURNING id, vehicle_id, name, interval_distance, interval_months, details, is_archived
'''),
        parameters: {
          'id': id,
          'vehicle_id': vehicleId,
          'name': name,
          'interval_distance': intervalDistance,
          'interval_months': intervalMonths,
          'details': details,
          'is_archived': isArchived,
          'now': _now(),
        },
      );
    } on UniqueViolationException {
      throw DuplicateId();
    }
    return rows.isEmpty ? null : ScheduleRecord.fromMap(rows.single.toColumnMap());
  }

  Future<List<ScheduleRecord>> fetchByVehicleId({required String vehicleId}) async {
    final rows = await _database.execute(
      Sql.named('''
${_selectWithLastService('schedules')}
WHERE schedule.vehicle_id = @vehicle_id:uuid
ORDER BY schedule.created_at
'''),
      parameters: {'vehicle_id': vehicleId},
    );
    return rows.map((row) => ScheduleRecord.fromMap(row.toColumnMap())).toList();
  }

  Future<ScheduleRecord?> fetchById({required String id}) async {
    final rows = await _database.execute(
      Sql.named('''
${_selectWithLastService('schedules')}
WHERE schedule.id = @id:uuid
'''),
      parameters: {'id': id},
    );
    return rows.isEmpty ? null : ScheduleRecord.fromMap(rows.single.toColumnMap());
  }

  Future<List<ScheduleRecord>> fetchAll() async {
    final rows = await _database.execute(
      Sql.named('''
${_selectWithLastService('schedules')}
ORDER BY schedule.created_at
'''),
    );
    return rows.map((row) => ScheduleRecord.fromMap(row.toColumnMap())).toList();
  }

  Future<ScheduleRecord?> update({
    required String id,
    required String name,
    required int? intervalDistance,
    required int? intervalMonths,
    required String details,
    required bool isArchived,
  }) async {
    final rows = await _database.execute(
      Sql.named('''
WITH updated_schedule AS (
    UPDATE schedules
    SET name = @name:text,
        interval_distance = @interval_distance:int4,
        interval_months = @interval_months:int4,
        details = @details:text,
        is_archived = @is_archived:boolean,
        updated_at = @now:timestamp
    WHERE id = @id:uuid
    RETURNING *
)
${_selectWithLastService('updated_schedule')}
'''),
      parameters: {
        'id': id,
        'name': name,
        'interval_distance': intervalDistance,
        'interval_months': intervalMonths,
        'details': details,
        'is_archived': isArchived,
        'now': _now(),
      },
    );
    if (rows.isEmpty) {
      return null;
    }
    return ScheduleRecord.fromMap(rows.single.toColumnMap());
  }

  Future<bool> delete({required String id}) async {
    final rows = await _database.execute(
      Sql.named('''
DELETE FROM schedules
WHERE id = @id:uuid
RETURNING id
'''),
      parameters: {'id': id},
    );
    return rows.isNotEmpty;
  }
}

class const ScheduleRecord({
  required final String id,
  required final String vehicleId,
  required final String name,
  required final int? intervalDistance,
  required final int? intervalMonths,
  required final String details,
  final bool isArchived = false,
  final ServiceRecord? lastService,
}) {
  static ScheduleRecord fromMap(Map<String, dynamic> map) => ScheduleRecord(
    id: map['id'] as String,
    vehicleId: map['vehicle_id'] as String,
    name: map['name'] as String,
    intervalDistance: map['interval_distance'] as int?,
    intervalMonths: map['interval_months'] as int?,
    details: map['details'] as String,
    isArchived: map['is_archived'] as bool,
    lastService: map['last_service_id'] == null
        ? null
        : ServiceRecord.fromMap({
            'id': map['last_service_id'],
            'vehicle_id': map['vehicle_id'],
            'date': map['last_service_date'],
            'odometer': map['last_service_odometer'],
            'details': map['last_service_details'],
          }),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'vehicle_id': vehicleId,
    'name': name,
    'interval_distance': intervalDistance,
    'interval_months': intervalMonths,
    'details': details,
    'is_archived': isArchived,
  };
}

typedef SchedulesTDAOProvider = SchedulesDAO Function(String ownerId);
