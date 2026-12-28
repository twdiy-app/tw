import 'package:server/src/db/database_config.dart';
import 'package:server/src/config/fallback_getter.dart';

class ServerConfig({
  required final Uri baseUri,
  required final String googleOAuthClientId,
  required final String googleOAuthClientSecret,
  required final DatabaseConfig systemDatabase,
  required final DatabaseConfig tenantDatabase,
  required final String instanceType,
}) {
  factory from(FallbackGetter get) => ServerConfig(
    baseUri: Uri.parse(get('BASE_URI', orElse: () => 'http://localhost:8080/api/v0')),
    googleOAuthClientId: get('GOOGLE_OAUTH_CLIENT_ID'),
    googleOAuthClientSecret: get('GOOGLE_OAUTH_CLIENT_SECRET'),
    systemDatabase: DatabaseConfig.system(get),
    tenantDatabase: DatabaseConfig.tenant(get),
    instanceType: get('INSTANCE_TYPE', orElse: () => 'prod'),
  );
}
