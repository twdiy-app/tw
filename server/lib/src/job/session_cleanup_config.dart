import 'package:server/src/db/database_config.dart';
import 'package:server/src/config/fallback_getter.dart';

class SessionCleanupConfig(final DatabaseConfig database, final Duration pendingSessionMaxAge) {
  this {
    if (pendingSessionMaxAge <= Duration.zero) {
      throw ArgumentError.value(pendingSessionMaxAge, 'pendingSessionMaxAge', 'Must be positive');
    }
  }

  factory from(FallbackGetter get) => SessionCleanupConfig(
    DatabaseConfig.tenant(get),
    Duration(seconds: int.parse(get('PENDING_SESSION_MAX_AGE_SECONDS', orElse: () => '900'))),
  );
}
