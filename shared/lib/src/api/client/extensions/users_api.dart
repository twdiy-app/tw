part of '../tw_api_client.dart';

extension UsersApi on TwApiClient {
  Future<User?> fetchCurrentUser() async {
    if (token == null) {
      throw StateError('Unauthenticated');
    }
    final resource = (await _jsonApi.fetchRelatedResource(
      ResourceType.sessions,
      'current',
      'user',
    )).resource;
    return resource?.toUser();
  }

  Future<User> updateUser(String id, {required bool sampleGaragePromptDisabled}) async {
    final response = await _jsonApi.updateResource(
      ResourceType.users,
      id,
      attributes: {'sample_garage_prompt_disabled': sampleGaragePromptDisabled},
    );
    final resource = response.resource;
    if (resource == null) throw InvalidResponse('Missing updated user');
    return resource.toUser();
  }
}
