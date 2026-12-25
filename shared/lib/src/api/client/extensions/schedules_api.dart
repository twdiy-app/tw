part of '../tw_api_client.dart';

extension SchedulesApi on TwApiClient {
  Future<List<Schedule>> listSchedules(String vehicleId) async {
    final response = await _jsonApi.fetchRelatedCollection(
      ResourceType.vehicles,
      vehicleId,
      'schedule',
    );
    return response.collection
        .map((resource) => resource.toSchedule(included: response.included))
        .toList();
  }

  Future<Schedule> createSchedule(
    String vehicleId, {
    String? id,
    required String name,
    int? intervalDistance,
    int? intervalMonths,
    String details = '',
  }) async {
    final one = {'vehicle': Identifier(ResourceType.vehicles, vehicleId)};
    final attributes = {
      'name': name,
      'interval_distance': intervalDistance,
      'interval_months': intervalMonths,
      'details': details,
    };
    if (id != null) {
      final response = await _jsonApi.create(
        ResourceType.schedules,
        id,
        one: one,
        attributes: attributes,
      );
      final resource = response.resource;
      if (resource == null) {
        throw InvalidResponse('Missing created schedule');
      }
      return resource.toSchedule();
    }
    final response = await _jsonApi.createNew(
      ResourceType.schedules,
      one: one,
      attributes: attributes,
    );
    return response.resource.toSchedule();
  }

  Future<Schedule?> updateSchedule(
    String scheduleId, {
    required String name,
    required int? intervalDistance,
    required int? intervalMonths,
    String? details,
    bool? isArchived,
  }) async {
    final response = await _jsonApi.updateResource(
      ResourceType.schedules,
      scheduleId,
      attributes: {
        'name': name,
        'interval_distance': intervalDistance,
        'interval_months': intervalMonths,
        'details': ?details,
        'is_archived': ?isArchived,
      },
    );
    return response.resource?.toSchedule();
  }

  Future<void> deleteSchedule(String scheduleId) async {
    await _jsonApi.deleteResource(ResourceType.schedules, scheduleId);
  }
}
