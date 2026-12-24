import 'dart:async';

import 'package:app/app/auth_service.dart';
import 'package:app/app/session_controller.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _AuthService extends Mock implements AuthService {}

void main() {
  late _AuthService auth;
  late SessionController session;

  setUp(() {
    auth = _AuthService();
    session = SessionController(auth);
    addTearDown(session.dispose);
  });

  test('retrying a failed restoration returns to loading and restores the user', () async {
    when(auth.restoreSession).thenAnswer((_) async => throw Exception('Offline'));
    await session.restore();
    expect(session.state, isA<SessionRestoreFailed>());

    when(auth.restoreSession).thenAnswer((_) async => samples.sampleUser);
    final retry = session.restore();
    expect(session.state, isA<RestoringSession>());
    await retry;

    final restored = session.state as SignedIn;
    expect(restored.user, samples.sampleUser);
    expect(restored.fromLogin, isFalse);
  });

  test('logout clears the signed-in user before the request completes', () async {
    when(auth.restoreSession).thenAnswer((_) async => null);
    await session.restore();
    expect(session.state, isA<SignedOut>());

    when(() => auth.login()).thenAnswer((_) async => samples.sampleUser);
    await session.login();
    final signedIn = session.state as SignedIn;
    expect(signedIn.user, samples.sampleUser);
    expect(signedIn.fromLogin, isTrue);

    final pending = Completer<void>();
    when(auth.logout).thenAnswer((_) => pending.future);
    final logout = session.logout();
    expect(session.state, isA<SignedOut>());
    pending.complete();
    await logout;
  });
}
