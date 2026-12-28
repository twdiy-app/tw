# TW Server

## Database

### Initial setup

Start PostgreSQL from the repository root:

```sh
docker compose -f server/docker-compose.yml up -d --wait
```
The root [Makefile](../Makefile) defines db-start and db-stop helpers.

The database is `tw_e2e` at `localhost:5432`. System credentials default to
`tw_system` / `tw_system` (`DATABASE_SYSTEM_USERNAME`, `DATABASE_SYSTEM_PASSWORD`).
Tenant credentials default to `tw_tenant` / `tw_tenant`
(`DATABASE_TENANT_USERNAME`, `DATABASE_TENANT_PASSWORD`).

## Session cleanup

Start the server once to apply the database migrations. From the `server`
directory, run `dart run bin/cleanup_sessions.dart` to delete pending sessions
older than `PENDING_SESSION_MAX_AGE_SECONDS` (default 900). The command uses
the tenant database credentials and exits after logging the count.

Local servers no longer schedule cleanup. With the local Compose stack running,
use `docker compose -f compose.local.yaml exec server /cleanup-sessions` from
the repository root. In Kubernetes the [server chart](helm/server/README.md)
schedules the command.

## Code Style

- Respect existing style.
- Follow `analysis_options.yaml`.
- Prefer primary constructors and declaring parameters.
- JSON:API resource attributes use `snake_case`
- Dart code uses `UpperCamelCase` for classes, `lowerCamelCase` for the rest. 
- Use ALL_CAPS for SQL keywords.
- Prefer `SELECT *` and `RETURNING *` when reading a complete record from one table.
- Always write SQL as multiline text blocks. Split SQL across lines by clause: verb, tables, `WHERE`, and `RETURNING`.

