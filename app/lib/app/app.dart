import 'package:app/app/app_dependencies.dart';
import 'package:app/app/auth_service.dart';
import 'package:app/app/operation_repo.dart';
import 'package:app/app/schedule_repo.dart';
import 'package:app/app/service_repo.dart';
import 'package:app/app/session_controller.dart';
import 'package:app/app/user_repo.dart';
import 'package:app/app/vehicle_repo.dart';
import 'package:app/ui/error_retry_view.dart';
import 'package:app/ui/garage/garage_screen.dart';
import 'package:app/ui/garage/sample_garage_dialog.dart';
import 'package:app/ui/loading_view.dart';
import 'package:app/ui/theme/app_theme.dart';
import 'package:app/ui/welcome/welcome_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class const TwApp({
  super.key,
  required final AuthService authService,
  required final UserRepo userRepo,
  required final VehicleRepo vehicleRepo,
  required final ScheduleRepo scheduleRepo,
  required final ServiceRepo serviceRepo,
  required final OperationRepo operationRepo,
}) extends StatefulWidget {
  @override
  State<TwApp> createState() => _TwAppState();
}

class _TwAppState() extends State<TwApp> {
  static const _garagePath = '/';
  static const _loginPath = '/login';

  late final _session = SessionController(widget.authService)..restore();
  late final _router = GoRouter(
    refreshListenable: _session,
    redirect: (_, state) => _redirect(state.uri.path),
    routes: [
      GoRoute(path: _garagePath, builder: _buildHome),
      GoRoute(path: _loginPath, builder: _buildHome),
    ],
  );

  String? _redirect(String path) => switch ((_session.state, path)) {
    (SignedOut(), _garagePath) => _loginPath,
    (SignedIn(), _loginPath) => _garagePath,
    _ => null,
  };

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDependencies(
    userRepo: widget.userRepo,
    vehicleRepo: widget.vehicleRepo,
    scheduleRepo: widget.scheduleRepo,
    serviceRepo: widget.serviceRepo,
    operationRepo: widget.operationRepo,
    child: MaterialApp.router(
      title: 'TorqueWrench DIY',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      routerConfig: _router,
    ),
  );

  Widget _buildHome(BuildContext context, GoRouterState state) => ListenableBuilder(
    listenable: _session,
    // The outgoing route stays mounted during a redirect. Only build the destination once.
    builder: (_, _) =>
        _redirect(state.uri.path) == null ? _home(_session.state) : const SizedBox.shrink(),
  );

  Widget _home(SessionState state) => switch (state) {
    RestoringSession() => const Scaffold(
      body: LoadingView(indicatorKey: ValueKey('session-loading')),
    ),
    SessionRestoreFailed() => Scaffold(
      body: ErrorRetryView(
        message: 'Could not restore your session.',
        errorTextKey: const ValueKey('session-restore-error'),
        retryButtonKey: const ValueKey('session-restore-retry'),
        onRetry: _session.restore,
      ),
    ),
    SignedOut() => WelcomeScreen(onLogin: _session.login),
    SignedIn(:final user, :final fromLogin) => GarageScreen(
      onLogout: _session.logout,
      userName: user.name,
      onEmptyGarage: fromLogin && !user.sampleGaragePromptDisabled
          ? (context) => SampleGarageDialog.show(context, user.id)
          : null,
    ),
  };
}
