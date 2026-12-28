import 'package:server/src/config/fallback_getter.dart';

class DatabaseConfig({
  required final String host,
  required final int port,
  required final String name,
  required final String username,
  required final String password,
}) {
  factory tenant(FallbackGetter get) => DatabaseConfig._from(get, 'TENANT', 'tw_tenant');

  factory system(FallbackGetter get) => DatabaseConfig._from(get, 'SYSTEM', 'tw_system');

  factory _from(FallbackGetter get, String role, String defaultUser) => DatabaseConfig(
    host: get('DATABASE_HOST', orElse: () => 'localhost'),
    port: int.parse(get('DATABASE_PORT', orElse: () => '5432')),
    name: get('DATABASE_NAME', orElse: () => 'tw_e2e'),
    username: get('DATABASE_${role}_USERNAME', orElse: () => defaultUser),
    password: get('DATABASE_${role}_PASSWORD', orElse: () => defaultUser),
  );
}
