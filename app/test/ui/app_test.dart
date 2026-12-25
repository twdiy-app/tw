import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';
import 'package:app/app/auth_service.dart';
import 'package:app/app/app.dart';
import 'package:app/app/app_dependencies.dart';
import 'package:app/testing/in_memory_user_repo.dart';
import 'package:app/testing/stub.dart';
import 'package:app/ui/garage/sample_garage_dialog.dart';
import 'package:app/testing/samples.dart' as samples;

import '../robots.dart';

final _samplePrompt = find.byType(SampleGarageDialog);

void main() {
  group('TwApp', () {
    testWidgets('uses the dark brand theme on a device set to light mode', (tester) async {
      final dispatcher = tester.platformDispatcher;
      dispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(_emptyApp());
      await tester.pumpAndSettle();

      final scheme = Theme.of(tester.element(findWelcomeScreen)).colorScheme;
      expect(scheme.brightness, Brightness.dark);
      expect(scheme.surface, const Color(0xFF143338));
      expect(scheme.primary, const Color(0xFFDAEF91));
    });

    testWidgets('reopening / keeps the garage at the root of the navigation stack', (tester) async {
      final auth = AuthServiceMock()..restoredUser = Future.value(samples.sampleUser);
      await tester.pumpWidget(_emptyApp(authService: auth));
      await tester.pumpAndSettle();

      await _openLocation(tester, '/');

      expect(findGarageScreen, findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isFalse);
    });

    _testUnknownLocation();
    _testSessionRedirects();
    _testSessionFlows();
    _testSampleGaragePrompt();
    _testSampleGarageErrors();
    _testOperationRepository();

    testWidgets('the garage shares user preferences and sample data with the app', (tester) async {
      final users = InMemoryUserRepo(samples.sampleUser);
      final app = _emptyApp(
        authService: AuthServiceMock()..restoredUser = Future.value(users.user),
        userRepo: users,
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      final dependencies = AppDependencies.read(tester.element(findGarageScreen));
      await dependencies.userRepo.update(samples.sampleUser.id, sampleGaragePromptDisabled: true);
      await dependencies.sampleGarageService.create();

      expect(users.user.sampleGaragePromptDisabled, isTrue);
      final vehicle = (await app.vehicleRepo.list()).single;
      expect(await app.scheduleRepo.list(vehicle.id), isNotEmpty);
      expect((await app.serviceRepo.list(vehicle.id)).first.operations, isNotEmpty);
    });
  });
}

String _location(WidgetTester tester, Finder screen) =>
    Router.of(tester.element(screen)).routeInformationProvider!.value.uri.toString();

Future<void> _openLocation(WidgetTester tester, String location) async {
  final channel = SystemChannels.navigation;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(MethodCall('pushRouteInformation', {'location': location})),
    null,
  );
  await tester.pumpAndSettle();
}

TwApp _emptyApp({AuthService? authService, InMemoryUserRepo? userRepo}) {
  final users = userRepo ?? InMemoryUserRepo(samples.sampleUser);
  final schedules = InMemoryScheduleRepo();
  final services = InMemoryServiceRepo();
  return TwApp(
    authService: authService ?? InMemoryAuthService(userRepo: users),
    userRepo: users,
    vehicleRepo: InMemoryVehicleRepo(),
    scheduleRepo: schedules,
    serviceRepo: services,
    operationRepo: InMemoryOperationRepo(scheduleRepo: schedules, serviceRepo: services),
  );
}

void _setInitialLocation(WidgetTester tester, String location) {
  tester.platformDispatcher.defaultRouteNameTestValue = location;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
}

void _testUnknownLocation() {
  for (final (user, home, screen) in [
    (null, '/login', findWelcomeScreen),
    (samples.sampleUser, '/', findGarageScreen),
  ]) {
    testWidgets('an unknown URL offers a way home to $home', (tester) async {
      _setInitialLocation(tester, '/missing/page');
      final auth = AuthServiceMock()..restoredUser = Future.value(user);
      await tester.pumpWidget(_emptyApp(authService: auth));
      await tester.pumpAndSettle();

      expect(find.text('Page not found'), findsOneWidget);
      await tester.tap(find.text('Go home'));
      await tester.pumpAndSettle();

      expect(screen, findsOneWidget);
      expect(_location(tester, screen), home);
    });
  }
}

void _testSessionRedirects() {
  testWidgets('login returns to the full URL requested before session restoration', (tester) async {
    const destination = '/?filter=a%26b&sort=name#vehicles';
    _setInitialLocation(tester, destination);
    final restoredUser = Completer<User?>();
    final auth = AuthServiceMock()..restoredUser = restoredUser.future;
    await tester.pumpWidget(_emptyApp(authService: auth));

    restoredUser.complete(null);
    await tester.pumpAndSettle();
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);

    expect(_location(tester, findGarageScreen), destination);
  });

  testWidgets('restoring a session on the login URL resumes the original destination', (
    tester,
  ) async {
    const destination = '/?filter=due#vehicles';
    await tester.pumpWidget(_emptyApp());
    await tester.pumpAndSettle();
    await _openLocation(tester, destination);
    final loginUrl = _location(tester, findWelcomeScreen);

    await tester.pumpWidget(const SizedBox.shrink());
    _setInitialLocation(tester, loginUrl);
    final auth = AuthServiceMock()..restoredUser = Future.value(samples.sampleUser);
    await tester.pumpWidget(_emptyApp(authService: auth));
    await tester.pumpAndSettle();

    expect(_location(tester, findGarageScreen), destination);
  });

  testWidgets('opening /login with an active session redirects to the garage', (tester) async {
    final auth = AuthServiceMock()..restoredUser = Future.value(samples.sampleUser);
    await tester.pumpWidget(_emptyApp(authService: auth));
    await tester.pumpAndSettle();

    await _openLocation(tester, '/login');

    expect(findGarageScreen, findsOneWidget);
    expect(_location(tester, findGarageScreen), '/');
  });
}

void _testSessionFlows() {
  testWidgets('opens the garage when startup restores a user', (tester) async {
    final restoredUser = Completer<User?>();
    await tester.pumpWidget(
      _emptyApp(authService: AuthServiceMock()..restoredUser = restoredUser.future),
    );

    expect(findWelcomeScreen, findsNothing);
    expect(findGarageScreen, findsNothing);

    restoredUser.complete(samples.sampleUser);
    await tester.pumpAndSettle();

    expect(GarageRobot(tester).userNameText.data, samples.sampleUser.name);
    expect(_samplePrompt, findsNothing);
  });

  testWidgets('cancelling logout keeps the user in the garage', (tester) async {
    await _loginToEmptyGarage(tester);
    final garage = GarageRobot(tester);
    await garage.declineSampleVehicle();

    await garage.tapLogoutButton(pump: .settle);
    await garage.cancelLogout();

    expect(find.byType(AlertDialog), findsNothing);
    expect(findGarageScreen, findsOneWidget);
  });

  testWidgets('Login opens Garage, Logout returns to Welcome', (WidgetTester tester) async {
    final welcome = WelcomeRobot(tester);
    final garage = GarageRobot(tester);

    final authResult = Completer<User>();
    const user = User('id', name: 'User Name', email: 'email');
    final authService = AuthServiceMock();
    authService.loginResult = authResult.future;

    await tester.pumpWidget(_emptyApp(authService: authService, userRepo: InMemoryUserRepo(user)));

    await tester.pumpAndSettle();
    expect(findWelcomeScreen, findsOneWidget);
    expect(findGarageScreen, findsNothing);
    expect(_location(tester, findWelcomeScreen), '/login');

    expect(welcome.loginButton.onPressed, isNotNull);

    await welcome.tapLoginButton();

    expect(welcome.loginButton.onPressed, isNull);

    authResult.complete(user);

    await tester.pumpAndSettle();

    expect(findWelcomeScreen, findsNothing);
    expect(findGarageScreen, findsOneWidget);
    expect(_location(tester, findGarageScreen), '/');
    expect(garage.userNameText.data, equals('User Name'));

    await garage.declineSampleVehicle();
    await garage.logout();

    expect(findWelcomeScreen, findsOneWidget);
    expect(findGarageScreen, findsNothing);
    expect(_location(tester, findWelcomeScreen), '/login');
  });
}

Future<TwApp> _loginToEmptyGarage(WidgetTester tester) async {
  final app = _emptyApp();
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  await WelcomeRobot(tester).tapLoginButton(pump: .settle);
  return app;
}

void _testSampleGaragePrompt() {
  testWidgets('declining leaves the garage empty and offers the sample on the next login', (
    tester,
  ) async {
    final app = await _loginToEmptyGarage(tester);
    expect(_samplePrompt, findsOneWidget);
    expect(await app.vehicleRepo.list(), isEmpty);

    final garage = GarageRobot(tester);
    await garage.declineSampleVehicle();
    expect(_samplePrompt, findsNothing);
    expect(await app.vehicleRepo.list(), isEmpty);

    await garage.logout();
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);
    expect(_samplePrompt, findsOneWidget);
  });

  for (final approve in [false, true]) {
    final action = approve ? 'approving' : 'declining';
    testWidgets('saves the opt-out when $action the sample vehicle', (tester) async {
      final app = await _loginToEmptyGarage(tester);
      final garage = GarageRobot(tester);
      await tester.tap(find.text("Don't show again"));
      await tester.pump();
      if (approve) {
        await garage.addSampleVehicle();
        final vehicle = (await app.vehicleRepo.list()).single;
        expect(garage.findVehicleCard(vehicle.id), findsOneWidget);
        await garage.tapVehicleMenuDelete(vehicle.id);
        await garage.confirmVehicleDeletion();
      } else {
        await garage.declineSampleVehicle();
      }
      expect(await app.vehicleRepo.list(), isEmpty);
      expect(_samplePrompt, findsNothing);
      await garage.logout();
      await WelcomeRobot(tester).tapLoginButton(pump: .settle);
      expect(findGarageScreen, findsOneWidget);
      expect(_samplePrompt, findsNothing);
    });
  }
}

void _testSampleGarageErrors() {
  testWidgets('only offers a sample after the first successful empty load', (tester) async {
    final app = _emptyApp();
    final pending = (app.vehicleRepo as InMemoryVehicleRepo).pauseNextList();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await WelcomeRobot(tester).tapLoginButton();
    await tester.pump();
    expect(_samplePrompt, findsNothing);
    pending.completeError(Exception('Offline'));
    await tester.pumpAndSettle();
    expect(_samplePrompt, findsNothing);
    await GarageRobot(tester).tapRetry(pump: .settle);
    expect(_samplePrompt, findsOneWidget);
  });

  testWidgets('a failed sample creation can be retried', (tester) async {
    final app = await _loginToEmptyGarage(tester);
    final pending = (app.vehicleRepo as InMemoryVehicleRepo).pauseNextCreate();
    final garage = GarageRobot(tester);
    await garage.addSampleVehicle(pump: .frame);
    pending.completeError(Exception('Offline'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not add'), findsOneWidget);
    await garage.addSampleVehicle();
    final vehicle = (await app.vehicleRepo.list()).single;
    expect(garage.findVehicleCard(vehicle.id), findsOneWidget);
  });

  testWidgets('closing after a partial failure shows the saved vehicle', (tester) async {
    final app = await _loginToEmptyGarage(tester);
    final pending = (app.scheduleRepo as InMemoryScheduleRepo).pauseNextCreate();
    final garage = GarageRobot(tester);
    await garage.addSampleVehicle(pump: .frame);
    pending.completeError(Exception('Offline'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final vehicle = (await app.vehicleRepo.list()).single;
    expect(garage.findVehicleCard(vehicle.id), findsOneWidget);
  });

  testWidgets('refreshes the garage if another vehicle appeared before approval', (tester) async {
    final app = await _loginToEmptyGarage(tester);
    final vehicle = samples.santaFe;
    await app.vehicleRepo.create(
      id: vehicle.id,
      name: vehicle.name,
      mileageUnit: vehicle.mileageUnit,
      manufactureDate: vehicle.manufactureDate,
    );
    final garage = GarageRobot(tester);
    await garage.addSampleVehicle();
    expect(garage.findVehicleCard(vehicle.id), findsOneWidget);
    expect(_samplePrompt, findsNothing);
  });
}

void _testOperationRepository() {
  testWidgets('passes the operation repository from login through garage and service history', (
    tester,
  ) async {
    final userRepo = InMemoryUserRepo(samples.sampleUser);
    final vehicleRepo = InMemoryVehicleRepo(initialVehicles: samples.sampleVehicles);
    final serviceRepo = InMemoryServiceRepo(initialServices: samples.sampleServices);
    final operationRepo = InMemoryOperationRepo(initialOperations: samples.sampleOperations);
    final welcome = WelcomeRobot(tester);
    final garage = GarageRobot(tester);
    final services = ServiceRobot(tester);
    final operations = OperationRobot(tester);
    await tester.pumpWidget(
      TwApp(
        authService: InMemoryAuthService(userRepo: userRepo),
        userRepo: userRepo,
        vehicleRepo: vehicleRepo,
        scheduleRepo: InMemoryScheduleRepo(),
        serviceRepo: serviceRepo,
        operationRepo: operationRepo,
      ),
    );
    await tester.pumpAndSettle();
    await welcome.tapLoginButton(pump: .settle);
    expect(_samplePrompt, findsNothing);
    await garage.tapVehicleMenuServices(samples.fourRunner.id);

    await services.tapServiceCard(samples.fourRunnerTireService.id);

    expect(findOperationScreen, findsOneWidget);
    expect(operations.vehicleNameText.data, equals(samples.fourRunner.name));
    final localizations = MaterialLocalizations.of(tester.element(operations.findServiceDateText));
    expect(
      operations.serviceDateText.data,
      contains(localizations.formatShortDate(samples.fourRunnerTireService.date.toLocalDateTime())),
    );
    expect(operations.findOperationCard(samples.tireRotationOperation.id), findsOneWidget);
    expect(operations.findOperationCard(samples.oilChangeOperation.id), findsNothing);
    expect(operationRepo.listCalls, equals(1));

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findServiceScreen, findsOneWidget);
    expect(serviceRepo.listCalls, equals(1));
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findGarageScreen, findsOneWidget);
    expect(vehicleRepo.listCalls, equals(1));
  });
}

class AuthServiceMock() implements AuthService {
  Future<User> loginResult = Future.value(User('id', name: 'name', email: 'email'));
  Future<User?> restoredUser = Future.value();

  @override
  Future<User?> restoreSession() => restoredUser;

  @override
  Future<User> login({
    Duration pollInterval = const Duration(seconds: 2),
    Duration pollTimeout = const Duration(seconds: 10),
  }) async => loginResult;

  @override
  Future<void> logout() async {}
}
