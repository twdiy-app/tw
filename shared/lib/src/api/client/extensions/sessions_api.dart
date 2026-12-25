part of '../tw_api_client.dart';

extension SessionsApi on TwApiClient {
  Future<Session> createSession() async {
    final response = await _jsonApi.createNew(ResourceType.sessions);
    final resource = response.resource;
    final token = resource.attributes['token'];
    if (token is! String) {
      throw InvalidResponse('Missing session token');
    }
    this.token = token;
    return resource.toSession();
  }

  Future<List<Resource>> listSessions() async =>
      (await _jsonApi.fetchCollection(ResourceType.sessions)).collection;

  Future<Session> fetchSession(String id) async {
    final r = await _jsonApi.fetchResource(ResourceType.sessions, id);
    return r.resource.toSession();
  }

  Future<Session> fetchCurrentSession() async {
    if (token == null) {
      throw StateError('Unauthenticated');
    }
    return fetchSession('current');
  }

  Future<void> deleteCurrentSession() async {
    if (token == null) {
      throw StateError('Unauthenticated');
    }
    try {
      await _jsonApi.deleteResource(ResourceType.sessions, 'current');
    } finally {
      token = null;
    }
  }

  Future<void> deleteSessionById(String id) async =>
      await _jsonApi.deleteResource(ResourceType.sessions, id);
}
