part of '../tw_api_client.dart';

extension OperationsApi on TwApiClient {
  Future<List<Operation>> listOperations(String serviceId) async =>
      (await _jsonApi.fetchRelatedCollection(
        ResourceType.services,
        serviceId,
        'operations',
      )).collection.map((it) => it.toOperation()).toList();

  Future<Operation> createOperation(
    String serviceId, {
    String? id,
    String? scheduleId,
    String? name,
    String? details,
  }) async {
    final one = {
      'service': Identifier(ResourceType.services, serviceId),
      if (scheduleId != null) 'schedule': Identifier(ResourceType.schedules, scheduleId),
    };
    final attributes = {'name': ?name, 'details': ?details};
    final resource = id == null
        ? (await _jsonApi.createNew(
            ResourceType.operations,
            one: one,
            attributes: attributes,
          )).resource
        : (await _jsonApi.create(
            ResourceType.operations,
            id,
            one: one,
            attributes: attributes,
          )).resource;
    if (resource == null) {
      throw InvalidResponse('Missing created operation');
    }
    return resource.toOperation();
  }

  Future<Operation?> updateOperation(
    String operationId, {
    String? scheduleId,
    String? name,
    String? details,
  }) async {
    final response = await _jsonApi.updateResource(
      ResourceType.operations,
      operationId,
      one: {'schedule': scheduleId == null ? null : Identifier(ResourceType.schedules, scheduleId)},
      attributes: {'name': ?name, 'details': ?details},
    );
    return response.resource?.toOperation();
  }

  Future<void> deleteOperation(String operationId) async {
    await _jsonApi.deleteResource(ResourceType.operations, operationId);
  }
}
