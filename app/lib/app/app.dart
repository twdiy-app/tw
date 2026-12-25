import 'package:app/app/app_dependencies.dart';
import 'package:app/app/auth_service.dart';
import 'package:app/app/operation_repo.dart';
import 'package:app/app/schedule_repo.dart';
import 'package:app/app/service_repo.dart';
import 'package:app/app/session_controller.dart';
import 'package:app/app/session_redirect.dart';
import 'package:app/app/user_repo.dart';
import 'package:app/app/vehicle_repo.dart';
import 'package:app/ui/error_retry_view.dart';
import 'package:app/ui/garage/garage_screen.dart';
import 'package:app/ui/garage/sample_garage_dialog.dart';
import 'package:app/ui/garage/vehicle_form_screen.dart';
import 'package:app/ui/garage/vehicle_loader.dart';
import 'package:app/ui/loading_view.dart';
import 'package:app/ui/not_found_screen.dart';
import 'package:app/ui/services/service_form_screen.dart';
import 'package:app/ui/services/service_loader.dart';
import 'package:app/ui/services/service_screen.dart';
import 'package:app/ui/theme/app_theme.dart';
import 'package:app/ui/welcome/welcome_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';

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
  final _vehicleChanges = _Changes();
  final _serviceChanges = _Changes();
  late final _session = SessionController(widget.authService)..restore();
  late final _router = GoRouter(
    refreshListenable: _session,
    redirect: (_, state) => sessionRedirect(_session.state, state.uri),
    errorBuilder: (context, _) => NotFoundScreen(onHome: () => context.go(garagePath)),
    routes: [
      GoRoute(
        path: garagePath,
        builder: _buildHome,
        routes: [
          GoRoute(path: newVehiclePath, builder: _buildNewVehicle),
          GoRoute(name: editVehicleRouteName, path: editVehiclePath, builder: _buildEditVehicle),
          GoRoute(
            name: serviceHistoryRouteName,
            path: serviceHistoryPath,
            builder: _buildServiceHistory,
            routes: [
              GoRoute(name: newServiceRouteName, path: 'new', builder: _buildNewService),
              GoRoute(
                name: editServiceRouteName,
                path: ':serviceId/edit',
                builder: _buildEditService,
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: loginPath, builder: _buildHome),
    ],
  );

  @override
  void initState() {
    super.initState();
    // The garage shortcut pushes the form without opening history underneath it.
    GoRouter.optionURLReflectsImperativeAPIs = true;
  }

  @override
  void dispose() {
    _router.dispose();
    _serviceChanges.dispose();
    _vehicleChanges.dispose();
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

  Widget _buildHome(BuildContext context, GoRouterState state) => _sessionPage(state, _garage);

  Widget _buildNewVehicle(BuildContext context, GoRouterState state) =>
      _sessionPage(state, (_) => VehicleFormScreen(onChanged: _vehicleChanges.changed));

  Widget _buildEditVehicle(BuildContext context, GoRouterState state) => _vehiclePage(
    context,
    state,
    (vehicle) => VehicleFormScreen(vehicle: vehicle, onChanged: _vehicleChanges.changed),
  );

  Widget _buildServiceHistory(BuildContext context, GoRouterState state) {
    final onChanged = _vehicleChanges.onReturn(ModalRoute.of(context)!);
    return _vehiclePage(
      context,
      state,
      (vehicle) =>
          ServiceScreen(vehicle: vehicle, onChanged: onChanged, serviceChanges: _serviceChanges),
    );
  }

  Widget _buildNewService(BuildContext context, GoRouterState state) => _vehiclePage(
    context,
    state,
    (vehicle) {
      if (state.extra == garagePath) {
        return ServiceFormScreen(
          vehicle: vehicle,
          onViewHistory: () =>
              context.pushNamed(serviceHistoryRouteName, pathParameters: {'vehicleId': vehicle.id}),
        );
      }
      return ServiceFormScreen(vehicle: vehicle, onChanged: _serviceChanges.changed);
    },
  );

  Widget _buildEditService(BuildContext context, GoRouterState state) => _vehiclePage(
    context,
    state,
    (vehicle) => ServiceLoader(
      vehicleId: vehicle.id,
      serviceId: state.pathParameters['serviceId']!,
      repo: widget.serviceRepo,
      onHome: () => context.go(garagePath),
      onMissing: _serviceChanges.changed,
      builder: (service) =>
          ServiceFormScreen(vehicle: vehicle, service: service, onChanged: _serviceChanges.changed),
    ),
  );

  Widget _vehiclePage(
    BuildContext context,
    GoRouterState state,
    Widget Function(Vehicle) builder,
  ) => _sessionPage(
    state,
    (_) => VehicleLoader(
      vehicleId: state.pathParameters['vehicleId']!,
      repo: widget.vehicleRepo,
      onHome: () => context.go(garagePath),
      onMissing: _vehicleChanges.changed,
      builder: builder,
    ),
  );

  Widget _sessionPage(GoRouterState state, Widget Function(SignedIn) signedIn) => ListenableBuilder(
    listenable: _session,
    // The outgoing route stays mounted during a redirect. Only build the destination once.
    builder: (_, _) => sessionRedirect(_session.state, state.uri) == null
        ? _screen(_session.state, signedIn)
        : const SizedBox.shrink(),
  );

  Widget _screen(SessionState state, Widget Function(SignedIn) signedIn) => switch (state) {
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
    SignedIn() => signedIn(state),
  };

  Widget _garage(SignedIn session) {
    final user = session.user;
    return GarageScreen(
      vehicleChanges: _vehicleChanges,
      onLogout: _session.logout,
      userName: user.name,
      onEmptyGarage: session.fromLogin && !user.sampleGaragePromptDisabled
          ? (context) => SampleGarageDialog.show(context, user.id)
          : null,
    );
  }
}

class _Changes extends ChangeNotifier {
  final _pending = <Route<dynamic>>{};

  VoidCallback onReturn(Route<dynamic> route) => () async {
    if (!_pending.add(route)) return;
    await route.popped;
    _pending.remove(route);
    changed();
  };

  void changed() {
    if (hasListeners) notifyListeners();
  }
}
