part of '../tw_api_client.dart';

extension ServicesApi on TwApiClient {
  Future<List<Service>> listServices(String vehicleId, {bool includeOperations = false}) async {
    final response = await _jsonApi.fetchRelatedCollection(
      ResourceType.vehicles,
      vehicleId,
      'service',
      query: [
        if (includeOperations) Include(['operations']),
      ],
    );
    final operationsById = {
      for (final resource in response.included)
        if (resource.type == ResourceType.operations) resource.id: resource.toOperation(),
    };
    return response.collection.map((resource) {
      final operations = resource.many('operations') ?? const <Identifier>[];
      return resource.toService(
        operations: List.unmodifiable(
          operations
              .where((identifier) => identifier.type == ResourceType.operations)
              .map((identifier) => operationsById[identifier.id])
              .whereType<Operation>(),
        ),
      );
    }).toList();
  }

  Future<Service> createService(
    String vehicleId, {
    String? id,
    required CalendarDate date,
    required int odometer,
    String details = '',
  }) async {
    final one = {'vehicle': Identifier(ResourceType.vehicles, vehicleId)};
    final attributes = {'date': date.toIsoDateString(), 'odometer': odometer, 'details': details};
    final resource = id == null
        ? (await _jsonApi.createNew(
            ResourceType.services,
            one: one,
            attributes: attributes,
          )).resource
        : (await _jsonApi.create(
            ResourceType.services,
            id,
            one: one,
            attributes: attributes,
          )).resource;
    if (resource == null) {
      throw InvalidResponse('Missing created service');
    }
    return resource.toService();
  }

  Future<Service?> updateService(
    String serviceId, {
    required CalendarDate date,
    required int odometer,
    String? details,
  }) async {
    final response = await _jsonApi.updateResource(
      ResourceType.services,
      serviceId,
      attributes: {'date': date.toIsoDateString(), 'odometer': odometer, 'details': ?details},
    );
    return response.resource?.toService();
  }

  Future<void> deleteService(String serviceId) async {
    await _jsonApi.deleteResource(ResourceType.services, serviceId);
  }
}
