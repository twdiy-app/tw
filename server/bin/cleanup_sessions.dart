import 'dart:io';

import 'package:server/src/job/session_cleanup_config.dart';
import 'package:server/src/auth/sessions_dao.dart';
import 'package:server/src/db/connection_from_config.dart';
import 'package:server/src/db/database.dart';
import 'package:server/src/log/log.dart';
import 'package:server/src/log/sink_log.dart';
import 'package:server/src/config/load_environment.dart';

Future<void> main() async {
  final config = SessionCleanupConfig.from(loadEnvironment());
  final log = SinkLog(stderr);
  final connection = await TenantConnection.fromConfig(config.database);
  try {
    final sessions = SessionsDAO(Database(connection));
    final count = await sessions.deletePendingOlderThan(config.pendingSessionMaxAge);
    log.info('Pending sessions removed: $count');
  } finally {
    await connection.close();
  }
}
