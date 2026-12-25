part of '../tw_api_client.dart';

extension VehiclesApi on TwApiClient {
  Future<Vehicle> createVehicle({
    String? id,
    required String name,
    required CalendarDate manufactureDate,
    MileageUnit mileageUnit = MileageUnit.mi,
    String details = '',
  }) async {
    final attributes = {
      'name': name,
      if (details.isNotEmpty) 'details': details,
      'manufacture_date': manufactureDate.toIsoDateString(),
      'mileage_unit': mileageUnit.name,
    };
    final resource = id == null
        ? (await _jsonApi.createNew(ResourceType.vehicles, attributes: attributes)).resource
        : (await _jsonApi.create(ResourceType.vehicles, id, attributes: attributes)).resource;
    if (resource == null) {
      throw InvalidResponse('Missing created vehicle');
    }
    return resource.toVehicle();
  }

  Future<List<Vehicle>> listVehicles() async =>
      (await _jsonApi.fetchCollection(ResourceType.vehicles)).collection
          .map((it) => it.toVehicle())
          .toList();

  Future<Vehicle> fetchVehicle(String id) async =>
      (await _jsonApi.fetchResource(ResourceType.vehicles, id)).resource.toVehicle();

  Future<Vehicle?> updateVehicle(
    String id, {
    String? name,
    CalendarDate? manufactureDate,
    MileageUnit? mileageUnit,
    String? details,
  }) async {
    final response = await _jsonApi.updateResource(
      ResourceType.vehicles,
      id,
      attributes: {
        'name': ?name,
        'details': ?details,
        'mileage_unit': ?mileageUnit?.name,
        if (manufactureDate != null) 'manufacture_date': manufactureDate.toIsoDateString(),
      },
    );
    return response.resource?.toVehicle();
  }

  Future<void> deleteVehicle(String id) async {
    await _jsonApi.deleteResource(ResourceType.vehicles, id);
  }
}
