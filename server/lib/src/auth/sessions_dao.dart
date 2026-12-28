import 'package:postgres/postgres.dart';
import 'package:server/src/auth/session_record.dart';
import 'package:server/src/db/database.dart';
import 'package:shared/resource_id.dart';
import 'package:shared/time.dart';

class SessionsDAO(final Database database, {final Now _now = DateTime.now}) {
  Future<SessionRecord> create({required String tokenHash}) async {
    final session = SessionRecord(
      id: ResourceId.generate(),
      nonce: ResourceId.generate(),
      tokenHash: tokenHash,
    );
    await database.execute(
      Sql.named('''
INSERT INTO sessions (id, token_hash, nonce, user_id, created_at, updated_at)
VALUES (@id:uuid, @token_hash:text, @nonce:text, @user_id:uuid, @now:timestamp, @now:timestamp)
'''),
      parameters: {...session.toMap(), 'now': _now()},
    );
    return session;
  }

  Future<SessionRecord?> fetch(String id) async {
    final rows = await database.execute(
      Sql.named('''
SELECT *
FROM sessions
WHERE id = @id:uuid
'''),
      parameters: {'id': id},
    );
    if (rows.isEmpty) return null;
    return SessionRecord.fromRow(rows.single);
  }

  Future<SessionRecord?> fetchByTokenHash(String tokenHash) async {
    final rows = await database.execute(
      Sql.named('''
SELECT *
FROM sessions
WHERE token_hash = @token_hash:text
'''),
      parameters: {'token_hash': tokenHash},
    );
    if (rows.isEmpty) return null;
    return SessionRecord.fromRow(rows.single);
  }

  Future<SessionRecord?> fetchByNonce(String nonce) async {
    final rows = await database.execute(
      Sql.named('''
SELECT *
FROM sessions
WHERE nonce = @nonce:text
'''),
      parameters: {'nonce': nonce},
    );
    if (rows.isEmpty) return null;
    return SessionRecord.fromRow(rows.single);
  }

  Future<List<SessionRecord>> fetchByUserId(String userId) async {
    final rows = await database.execute(
      Sql.named('''
SELECT *
FROM sessions
WHERE user_id = @user_id:uuid
ORDER BY created_at
'''),
      parameters: {'user_id': userId},
    );
    return rows.map(SessionRecord.fromRow).toList();
  }

  Future<SessionRecord?> linkUserByNonce({required String nonce, required String userId}) async {
    final rows = await database.execute(
      Sql.named('''
UPDATE sessions
SET user_id = @user_id:uuid, nonce = NULL, updated_at = @now:timestamp
WHERE nonce = @nonce:text
RETURNING *
'''),
      parameters: {'nonce': nonce, 'user_id': userId, 'now': _now()},
    );
    if (rows.isEmpty) return null;
    return SessionRecord.fromRow(rows.single);
  }

  Future<int> deletePendingOlderThan(Duration maxAge) async {
    final result = await database.execute(
      Sql.named('''
DELETE FROM sessions
WHERE user_id IS NULL
  AND created_at < @cutoff:timestamp
'''),
      parameters: {'cutoff': _now().subtract(maxAge)},
    );
    return result.affectedRows;
  }

  Future<bool> delete({required String id, required String userId}) async {
    final rows = await database.execute(
      Sql.named('''
DELETE FROM sessions
WHERE id = @id:uuid AND user_id = @user_id:uuid
RETURNING id
'''),
      parameters: {'id': id, 'user_id': userId},
    );
    return rows.isNotEmpty;
  }
}
