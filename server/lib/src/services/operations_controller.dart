import 'package:http_interop/http_interop.dart';
import 'package:json_api/document.dart';
import 'package:json_api/routing.dart';
import 'package:json_api/server.dart';
import 'package:server/src/auth/request_ext.dart';
import 'package:server/src/db/duplicate_id.dart';
import 'package:server/src/db/invalid_record.dart';
import 'package:server/src/json_api/base_controller.dart';
import 'package:server/src/services/operation_resource.dart';
import 'package:server/src/services/operations_dao.dart';
import 'package:server/src/validation/uuid.dart';
import 'package:shared/api.dart';
import 'package:uuid/uuid.dart';

class OperationsController(final OperationsDAOProvider _ownedOperations, final UriBuilder _uriFor)
    extends BaseController {
  static const _uuid = Uuid();

  @override
  Future<Response> createResource(
    Request request,
    CollectionTarget target,
    NewResource newResource,
  ) async {
    final id = newResource.id;
    if (id != null && !isUuidV4(id)) {
      return badRequest(OutboundErrorDocument([ErrorObject(title: 'Invalid ID')]));
    }
    final resource = newResource.toResource(_uuid.v4);
    final service = resource.one('service');
    if (service == null || service.isEmpty || service.single.type != ResourceType.services) {
      return badRequest();
    }
    final schedule = resource.one('schedule');
    if (resource.relationships.containsKey('schedule') && schedule == null ||
        schedule?.isNotEmpty == true && schedule!.single.type != ResourceType.schedules) {
      return badRequest();
    }
    final serviceId = service.single.id;
    final scheduleId = schedule?.singleOrNull?.id;
    if (!isUuidV4(serviceId) || scheduleId != null && !isUuidV4(scheduleId)) {
      return badRequest();
    }
    final attributes = resource.attributes;
    if (!_isValid(attributes, nameRequired: scheduleId == null)) return badRequest();
    final OperationRecord? operation;
    try {
      operation = await _ownedOperations(request.userId).create(
        id: resource.id,
        serviceId: serviceId,
        scheduleId: scheduleId,
        name: attributes['name'] as String?,
        details: attributes['details'] as String?,
      );
    } on InvalidRecord {
      return badRequest();
    } on DuplicateId {
      return conflict();
    }
    if (operation == null) return notFound();
    return created(
      OutboundDataDocument.resource(OperationResource(operation)),
      _uriFor(ResourceTarget(target.type, operation.id)).toString(),
    );
  }

  @override
  Future<Response> updateResource(Request request, ResourceTarget target, Resource resource) async {
    if (resource.relationships.containsKey('service')) return badRequest();
    final schedule = resource.one('schedule');
    if (schedule?.isNotEmpty == true && schedule!.single.type != ResourceType.schedules) {
      return badRequest();
    }
    final scheduleId = schedule?.singleOrNull?.id;
    final attributes = resource.attributes;
    if (!_isValid(attributes)) return badRequest();
    final OperationRecord? operation;
    try {
      operation = await _ownedOperations(request.userId).update(
        id: target.id,
        scheduleId: scheduleId,
        name: attributes['name'] as String?,
        details: attributes['details'] as String?,
      );
    } on InvalidRecord {
      return badRequest();
    }
    if (operation == null) return notFound();
    return ok(OutboundDataDocument.resource(OperationResource(operation)));
  }

  @override
  Future<Response> fetchResource(Request request, ResourceTarget target) async {
    final operation = await _ownedOperations(request.userId).fetchById(target.id);
    return operation == null
        ? notFound()
        : ok(OutboundDataDocument.resource(OperationResource(operation)));
  }

  @override
  Future<Response> deleteResource(Request request, ResourceTarget target) async =>
      await _ownedOperations(request.userId).delete(target.id) ? noContent() : notFound();

  static bool _isValid(Map<String, dynamic> attributes, {bool nameRequired = false}) {
    final name = attributes['name'];
    final details = attributes['details'];
    final validName = attributes.containsKey('name')
        ? name is String && name.trim().isNotEmpty
        : !nameRequired;
    return validName && (details == null || details is String);
  }
}
