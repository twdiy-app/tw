import 'package:postgres/postgres.dart';
import 'package:server/src/db/database_config.dart';

extension type SystemConnection(Connection _connection) implements Connection {
  static Future<SystemConnection> fromConfig(DatabaseConfig config) async =>
      SystemConnection(await _openConnection(config));
}

extension type TenantConnection(Connection _connection) implements Connection {
  static Future<TenantConnection> fromConfig(DatabaseConfig config) async =>
      TenantConnection(await _openConnection(config));
}

Future<Connection> _openConnection(DatabaseConfig config) => Connection.open(
  Endpoint(
    host: config.host,
    port: config.port,
    database: config.name,
    username: config.username,
    password: config.password,
  ),
  settings: ConnectionSettings(sslMode: SslMode.disable),
);
