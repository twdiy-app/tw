import 'package:app/app/session_controller.dart';
import 'package:app/app/session_redirect.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const invalidDestinations = [
    'https://example.org/',
    '//example.org/',
    '/login',
    'vehicles/123/edit',
  ];
  for (final destination in invalidDestinations) {
    test('login falls back to the garage for $destination', () {
      const session = SignedIn(samples.sampleUser, fromLogin: true);
      final login = Uri(path: '/login', queryParameters: {'from': destination});

      expect(sessionRedirect(session, login), '/');
    });
  }
}
