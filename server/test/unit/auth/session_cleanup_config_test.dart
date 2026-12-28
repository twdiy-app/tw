import 'package:server/src/job/session_cleanup_config.dart';
import 'package:test/test.dart';

void main() {
  SessionCleanupConfig config([String? age]) => SessionCleanupConfig.from(
    (key, {orElse}) => switch (key) {
      'PENDING_SESSION_MAX_AGE_SECONDS' => age ?? orElse!(),
      'DATABASE_TENANT_USERNAME' => 'cleanup',
      'DATABASE_TENANT_PASSWORD' => 'test-password',
      _ => orElse!(),
    },
  );

  test('cleanup uses tenant credentials and defaults to 15 minutes', () {
    final cleanup = config();
    expect(cleanup.database.username, 'cleanup');
    expect(cleanup.database.password, 'test-password');
    expect(cleanup.pendingSessionMaxAge, const Duration(minutes: 15));
  });

  test('cleanup uses the configured age in seconds', () {
    expect(config('75').pendingSessionMaxAge, const Duration(seconds: 75));
  });

  test('cleanup rejects non-positive ages', () {
    for (final age in ['0', '-1']) {
      expect(() => config(age), throwsArgumentError);
    }
  });
}
