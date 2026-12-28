import 'package:http_interop/http_interop.dart';
import 'package:json_api/routing.dart';
import 'package:server/src/auth/oauth/google_oauth.dart';
import 'package:server/src/auth/oauth/oauth.dart';
import 'package:server/src/auth/oauth/test_oauth.dart';
import 'package:server/src/auth/oauth_controller.dart';
import 'package:server/src/auth/sessions_dao.dart';
import 'package:server/src/db/apply_migrations.dart';
import 'package:server/src/db/connection_from_config.dart';
import 'package:server/src/db/database.dart';
import 'package:server/src/http/logging_middleware.dart';
import 'package:server/src/http/responses.dart';
import 'package:server/src/http/routing_handler.dart';
import 'package:server/src/json_api/json_api_handler.dart';
import 'package:server/src/k8s/container_probes.dart';
import 'package:server/src/log/log.dart';
import 'package:server/src/server/before_api_dispatch.dart';
import 'package:server/src/server/create_api_controllers.dart';
import 'package:server/src/server/server_config.dart';
import 'package:server/src/users/users_dao.dart';
import 'package:shared/resource_id.dart';
import 'package:shared/time.dart';

class Server(
  final ServerConfig _config, {
  final Now _now = DateTime.now,
  final Handler _catchAll = plainNotFound,
  final Log _log = const NoLog(),
}) implements ContainerProbes {
  static const _googleOAuthCallbackPath = '/auth/google/callback';
  final _routes = <Route>[];
  TenantConnection? _tenantConnection;
  final OAuth _oauth = (switch (_config.instanceType) {
    'test' => TestOAuth(),
    _ => GoogleOAuthClient(
      clientId: _config.googleOAuthClientId,
      clientSecret: _config.googleOAuthClientSecret,
      redirectUri: _config.baseUri.replace(path: _googleOAuthCallbackPath).toString(),
    ),
  });
  late final _handler = newLoggingMiddleware(_log, () => ResourceId.generate().split('-').last)(
    routingHandler(_routes, _catchAll),
  );
  var _isReady = false;

  Future<void> start() async {
    await _applyMigrations();
    final tenantConnection = await TenantConnection.fromConfig(_config.tenantDatabase);
    _tenantConnection = tenantConnection;
    final db = Database(tenantConnection);
    final sessions = SessionsDAO(db, now: _now);
    final users = UsersDAO(db, now: _now);
    _setupRoutes(tenantConnection, sessions, users);
    _isReady = true;
  }

  void _setupRoutes(TenantConnection connection, SessionsDAO sessions, UsersDAO users) {
    final uriDesign = StandardUriDesign(_config.baseUri);
    final controllers = createApiControllers(
      connection: connection,
      oauth: _oauth,
      sessions: sessions,
      users: users,
      uriFor: uriDesign.uri,
      now: _now,
    );
    final oauthController = OAuthController(_oauth, sessions, users);
    _routes.addAll([
      Route(
        matches: (rq) => rq.uri.path.startsWith(_config.baseUri.path),
        handler: jsonApiHandler(
          uriDesign: uriDesign,
          controllers: controllers,
          beforeDispatch: beforeApiDispatch(sessions),
          log: _log,
        ),
      ),
      Route(
        matches: (rq) => rq.uri.path == _googleOAuthCallbackPath,
        handler: oauthController.finishOAuth,
      ),
    ]);
  }

  Future<void> _applyMigrations() async {
    final systemConnection = await SystemConnection.fromConfig(_config.systemDatabase);
    try {
      await applyMigrations(systemConnection, _log);
    } finally {
      await systemConnection.close();
    }
  }

  Future<void> stop() async {
    _isReady = false;
    _routes.clear();
    await _tenantConnection?.close();
  }

  Future<Response> handler(Request rq) => _handler(rq);

  @override
  bool isReady() => _isReady;

  @override
  bool isLive() => true;

  @override
  bool isStarted() => true;
}
