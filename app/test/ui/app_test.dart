import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';
import 'package:shared/time.dart';
import 'package:app/app/auth_service.dart';
import 'package:app/app/app.dart';
import 'package:app/app/app_dependencies.dart';
import 'package:app/testing/in_memory_user_repo.dart';
import 'package:app/testing/stub.dart';
import 'package:app/ui/garage/sample_garage_dialog.dart';
import 'package:app/ui/garage/vehicle_form_screen.dart';
import 'package:app/ui/not_found_screen.dart';
import 'package:app/ui/services/service_form_screen.dart';
import 'package:app/ui/services/service_screen.dart';
import 'package:app/testing/samples.dart' as samples;

import '../robots.dart';

final _goHomeButton = find.byKey(NotFoundScreen.homeButtonKey);
final _viewHistoryButton = find.byKey(ServiceFormScreen.viewHistoryButtonKey);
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
    _testGarageVisibility();
    _testAddVehicle();
    _testEditVehicle();
    _testMissingVehicle();
    _testSampleGaragePrompt();
    _testSampleGarageErrors();
    group('Service history', _testServiceHistory);
    group('New Service', _testNewService);
    group('Edit Service', _testEditService);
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

Future<InMemoryVehicleRepo> _openSampleGarage(WidgetTester tester) async {
  final auth = AuthServiceMock()..restoredUser = Future.value(samples.sampleUser);
  final app = _emptyApp(authService: auth);
  final repo = app.vehicleRepo as InMemoryVehicleRepo;
  for (final vehicle in samples.sampleVehicles) {
    repo.vehicles[vehicle.id] = vehicle;
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  return repo;
}

void _testGarageVisibility() {
  testWidgets('opens schedules for the selected vehicle and refreshes the garage on return', (
    WidgetTester tester,
  ) async {
    final app = _serviceHistoryApp();
    final repo = app.vehicleRepo as InMemoryVehicleRepo;
    final garage = GarageRobot(tester);
    final vehicle = samples.fourRunner;
    (app.scheduleRepo as InMemoryScheduleRepo).schedules.addAll({
      for (final schedule in samples.sampleSchedules) schedule.id: schedule,
    });
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await garage.tapVehicleMenuSchedules(vehicle.id);

    expect(findScheduleScreen, findsOneWidget);
    expect(findGarageScreen, findsNothing);
    expect(find.text(vehicle.name), findsOneWidget);
    expect(find.byIcon(Icons.event_repeat), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    expect(find.text(samples.tireRotation.name), findsOneWidget);
    expect(find.text(samples.oilChange.name), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findScheduleScreen, findsNothing);
    expect(findGarageScreen, findsOneWidget);
    for (final sample in samples.sampleVehicles) {
      expect(garage.findVehicleCard(sample.id), findsOneWidget);
    }
    expect(repo.listCalls, 2);
  });

  testWidgets('returning to the garage through the browser shows changes made elsewhere', (
    tester,
  ) async {
    final repo = await _openSampleGarage(tester);
    final garage = GarageRobot(tester);
    await garage.tapVehicleMenuServices(samples.santaFe.id);
    await repo.delete(samples.fourRunner.id);

    await _openLocation(tester, '/');

    expect(garage.findVehicleCard(samples.santaFe.id), findsOneWidget);
    expect(garage.findVehicleCard(samples.fourRunner.id), findsNothing);
    expect(repo.listCalls, 2);
  });

  testWidgets('dismissing a menu or confirmation leaves the garage alone', (tester) async {
    final repo = await _openSampleGarage(tester);
    final garage = GarageRobot(tester);
    await garage.tapVehicleMenuDelete(samples.santaFe.id);
    await garage.cancelVehicleDeletion();
    expect(repo.listCalls, 1);
  });
}

void _testAddVehicle() {
  const location = '/vehicles/new';

  testWidgets('Back from Add Vehicle refreshes the garage without a save', (tester) async {
    final repo = await _openSampleGarage(tester);

    await GarageRobot(tester).tapNewVehicle();
    expect(_location(tester, findVehicleFormScreen), location);
    expect(findGarageScreen, findsNothing);
    await repo.delete(samples.fourRunner.id);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(_location(tester, findGarageScreen), '/');
    expect(findVehicleFormScreen, findsNothing);
    expect(find.text(samples.santaFe.name), findsOneWidget);
    expect(find.text(samples.fourRunner.name), findsNothing);
    expect(repo.listCalls, 2);
  });

  testWidgets('the new vehicle link survives login and saving refreshes the garage', (
    tester,
  ) async {
    _setInitialLocation(tester, location);
    final app = _emptyApp();
    final repo = app.vehicleRepo as InMemoryVehicleRepo;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(findVehicleFormScreen, findsNothing);
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);
    expect(_location(tester, findVehicleFormScreen), location);
    expect(_samplePrompt, findsNothing);

    final form = VehicleFormRobot(tester);
    await form.enterName('New Car');
    await form.selectMileageUnit('km');
    await form.selectDayAndConfirm('2');
    await form.saveForm(pump: .settle);

    expect(_location(tester, findGarageScreen), '/');
    expect(findVehicleFormScreen, findsNothing);
    expect(find.text('New Car'), findsOneWidget);
    expect(repo.listCalls, 1);
  });

  testWidgets('a create conflict on a direct link keeps the draft and refreshes the garage', (
    tester,
  ) async {
    _setInitialLocation(tester, location);
    final restored = Completer<User?>();
    final app = _emptyApp(authService: AuthServiceMock()..restoredUser = restored.future);
    final repo = app.vehicleRepo as InMemoryVehicleRepo;
    await tester.pumpWidget(app);
    expect(findVehicleFormScreen, findsNothing);
    restored.complete(samples.sampleUser);
    await tester.pumpAndSettle();
    expect(_location(tester, findVehicleFormScreen), location);

    final form = VehicleFormRobot(tester);
    await form.enterName('New Car');
    await form.selectDayAndConfirm('2');
    final pending = repo.pauseNextCreate();
    await form.saveForm();
    final id = repo.createIds.single;
    repo.vehicles[id] = Vehicle(
      id,
      name: 'New Car',
      manufactureDate: form.selectedDate!,
      mileageUnit: .mi,
    );
    pending.completeError(Exception('Response lost'));
    await tester.pumpAndSettle();
    expect(repo.listCalls, 0);

    await form.saveForm(pump: .settle);
    expect(_location(tester, findVehicleFormScreen), location);
    expect(find.byKey(VehicleFormScreen.errorSnackBarKey), findsOneWidget);
    expect(
      find.text('This vehicle ID already exists. Go back to check the garage.'),
      findsOneWidget,
    );
    expect(form.name, 'New Car');
    expect(form.saveButton.enabled, isTrue);
    expect(repo.createIds, [id, id]);
    expect(repo.listCalls, 0);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_location(tester, findGarageScreen), '/');
    expect(GarageRobot(tester).findVehicleCard(id), findsOneWidget);
    expect(repo.listCalls, 1);
  });
}

void _testEditVehicle() {
  final vehicle = samples.fourRunner;
  final location = '/vehicles/${vehicle.id}/edit';

  testWidgets('Edit opens the selected vehicle URL and saving refreshes the garage', (
    tester,
  ) async {
    final repo = await _openSampleGarage(tester);

    await GarageRobot(tester).tapVehicleMenuEdit(vehicle.id);
    final form = VehicleFormRobot(tester);
    expect(_location(tester, findVehicleFormScreen), location);
    expect(form.name, vehicle.name);
    expect(findGarageScreen, findsNothing);

    await form.enterName('New Name');
    await form.enterDetails('- Winter tires');
    await form.selectDayAndConfirm('13');
    await form.saveForm(pump: .settle);

    expect(_location(tester, findGarageScreen), '/');
    expect(findVehicleFormScreen, findsNothing);
    expect(find.text(vehicle.name), findsNothing);
    expect(find.text('New Name'), findsOneWidget);
    expect(find.text('Winter tires', findRichText: true), findsOneWidget);
    expect(repo.listCalls, 2);
  });

  testWidgets('an edit link survives login and Back discards unsaved changes', (tester) async {
    _setInitialLocation(tester, location);
    final app = _emptyApp();
    final repo = app.vehicleRepo as InMemoryVehicleRepo;
    repo.vehicles[vehicle.id] = vehicle;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(findVehicleFormScreen, findsNothing);
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);

    expect(_location(tester, findVehicleFormScreen), location);
    final form = VehicleFormRobot(tester);
    expect(form.name, vehicle.name);
    await form.enterName('Discard me');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(_location(tester, findGarageScreen), '/');
    expect(find.text(vehicle.name), findsOneWidget);
    expect(repo.listCalls, 1);
  });
}

void _testMissingVehicle() {
  final vehicle = samples.fourRunner;
  for (final action in ['Go home', 'Back']) {
    testWidgets('a vehicle deleted elsewhere stays out of the garage after $action', (
      tester,
    ) async {
      final repo = await _openSampleGarage(tester);
      final garage = GarageRobot(tester);
      await repo.delete(vehicle.id);
      await garage.tapVehicleMenuEdit(vehicle.id);
      expect(find.text('Vehicle not found'), findsOneWidget);

      if (action == 'Go home') {
        await tester.tap(_goHomeButton);
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();

      expect(_location(tester, findGarageScreen), '/');
      expect(garage.findVehicleCard(vehicle.id), findsNothing);
      expect(garage.findVehicleCard(samples.santaFe.id), findsOneWidget);
    });
  }

  testWidgets('an edit link to a missing vehicle offers a way back to the garage', (tester) async {
    _setInitialLocation(tester, '/vehicles/${vehicle.id}/edit');
    final auth = AuthServiceMock()..restoredUser = Future.value(samples.sampleUser);
    await tester.pumpWidget(_emptyApp(authService: auth));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle not found'), findsOneWidget);
    await tester.tap(_goHomeButton);
    await tester.pumpAndSettle();
    expect(_location(tester, findGarageScreen), '/');
  });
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
      await tester.tap(_goHomeButton);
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

TwApp _serviceHistoryApp({
  bool signedIn = true,
  Iterable<Vehicle>? vehicles,
  Iterable<Service> services = const [],
}) {
  final auth = AuthServiceMock();
  if (signedIn) auth.restoredUser = Future.value(samples.sampleUser);
  final app = _emptyApp(authService: auth);
  final vehicleRepo = app.vehicleRepo as InMemoryVehicleRepo;
  final serviceRepo = app.serviceRepo as InMemoryServiceRepo;
  for (final vehicle in vehicles ?? samples.sampleVehicles) {
    vehicleRepo.vehicles[vehicle.id] = vehicle;
  }
  for (final service in services) {
    serviceRepo.services[service.id] = service;
  }
  return app;
}

void _testServiceHistory() {
  testWidgets('a service history link survives login and Back returns to the garage', (
    tester,
  ) async {
    final vehicle = samples.santaFe;
    final path = '/vehicles/${vehicle.id}/services';
    _setInitialLocation(tester, path);
    final service = samples.santaFeOilService;
    final app = _serviceHistoryApp(signedIn: false, services: [service]);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(findWelcomeScreen, findsOneWidget);
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);
    expect(_location(tester, findServiceScreen), path);
    expect(ServiceRobot(tester).findServiceCard(service.id), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_location(tester, findGarageScreen), '/');
  });

  for (final service in samples.sampleServices) {
    testWidgets('opens ${service.vehicleId} services and refreshes the garage on return', (
      tester,
    ) async {
      final app = _serviceHistoryApp(services: samples.sampleServices);
      final repo = app.vehicleRepo as InMemoryVehicleRepo;
      final serviceRepo = app.serviceRepo as InMemoryServiceRepo;
      final garage = GarageRobot(tester);
      final services = ServiceRobot(tester);
      final vehicle = repo.vehicles[service.vehicleId]!;
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      await garage.tapVehicleMenuServices(vehicle.id);

      expect(_location(tester, findServiceScreen), '/vehicles/${vehicle.id}/services');
      expect(findGarageScreen, findsNothing);
      expect(find.text(vehicle.name), findsOneWidget);
      expect(find.byIcon(Icons.build_outlined), findsOneWidget);
      expect(services.findServiceCard(service.id), findsOneWidget);
      for (final other in samples.sampleServices.where((s) => s.vehicleId != vehicle.id)) {
        expect(services.findServiceCard(other.id), findsNothing);
      }
      expect(serviceRepo.listCalls, equals(1));

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(findServiceScreen, findsNothing);
      expect(findGarageScreen, findsOneWidget);
      expect(_location(tester, findGarageScreen), '/');
      for (final sample in samples.sampleVehicles) {
        expect(garage.findVehicleCard(sample.id), findsOneWidget);
      }
      expect(repo.listCalls, equals(2));
    });
  }

  _testServiceOdometer();
}

void _testNewService() {
  final vehicle = samples.santaFe;
  final historyPath = '/vehicles/${vehicle.id}/services';
  final path = '$historyPath/new';

  testWidgets('a direct link survives login and Back opens history', (tester) async {
    _setInitialLocation(tester, path);
    final app = _serviceHistoryApp(signedIn: false);
    final repo = app.serviceRepo as InMemoryServiceRepo;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(findWelcomeScreen, findsOneWidget);
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);

    expect(_location(tester, findServiceFormScreen), path);
    expect(find.text(vehicle.name), findsOneWidget);
    expect(repo.listCalls, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_location(tester, findServiceScreen), historyPath);
    expect(repo.listCalls, 1);
  });

  testWidgets('saving from history returns to the updated list', (tester) async {
    final app = _serviceHistoryApp(services: samples.sampleServices);
    final repo = app.serviceRepo as InMemoryServiceRepo;
    final services = ServiceRobot(tester);
    final form = ServiceFormRobot(tester);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await GarageRobot(tester).tapVehicleMenuServices(vehicle.id);
    await services.tapNewService();
    expect(_location(tester, findServiceFormScreen), path);
    await form.enterOdometer('123456');
    await form.enterDetails('New service');

    await form.saveForm(pump: .settle);

    expect(_location(tester, findServiceScreen), historyPath);
    expect(repo.listCalls, 2);
    final created = repo.services[repo.createIds.single]!;
    expect(created.vehicleId, vehicle.id);
    expect(created.odometer, 123456);
    expect(services.findServiceCard(created.id), findsOneWidget);
    expect(find.text('New service'), findsOneWidget);
    expect(services.findServiceCard(samples.santaFeOilService.id), findsOneWidget);
    expect(services.findServiceCard(samples.fourRunnerTireService.id), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect((app.vehicleRepo as InMemoryVehicleRepo).listCalls, 2);
  });

  _testCancelNewService();
  _testShortcutRetry();
  _testHistoryConflict();
  _testShortcutHistory();
  _testShortcutConflict();
}

void _testCancelNewService() {
  for (final vehicle in samples.sampleVehicles) {
    for (final shortcut in [false, true]) {
      final origin = shortcut ? 'garage' : 'history';
      testWidgets('Back returns to $origin for ${vehicle.name} without saving', (tester) async {
        final app = _serviceHistoryApp(services: samples.sampleServices);
        final repo = app.serviceRepo as InMemoryServiceRepo;
        final garage = GarageRobot(tester);
        final history = ServiceRobot(tester);
        final form = ServiceFormRobot(tester);
        final historyPath = '/vehicles/${vehicle.id}/services';
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        if (shortcut) {
          await garage.tapVehicleNewService(vehicle.id);
        } else {
          await garage.tapVehicleMenuServices(vehicle.id);
          await history.tapNewService();
        }

        expect(_location(tester, findServiceFormScreen), '$historyPath/new');
        expect(find.text(vehicle.name), findsOneWidget);
        expect(form.mileageUnitLabel, vehicle.mileageUnit.name);
        expect(form.selectedDate, CalendarDate.today());
        expect(form.odometer, isEmpty);
        expect(form.saveButton.enabled, isTrue);
        await form.enterOdometer('12345');
        await tester.pageBack();
        await tester.pumpAndSettle();

        if (shortcut) {
          expect(_location(tester, findGarageScreen), '/');
          for (final sample in samples.sampleVehicles) {
            expect(garage.findVehicleCard(sample.id), findsOneWidget);
          }
        } else {
          expect(_location(tester, findServiceScreen), historyPath);
          for (final service in samples.sampleServices.where((s) => s.vehicleId == vehicle.id)) {
            expect(history.findServiceCard(service.id), findsOneWidget);
          }
        }
        expect(repo.createIds, isEmpty);
        expect(repo.listCalls, shortcut ? 0 : 2);
        expect((app.vehicleRepo as InMemoryVehicleRepo).listCalls, shortcut ? 2 : 1);
        expect((app.operationRepo as InMemoryOperationRepo).listCalls, 0);
      });
    }
  }
}

void _testShortcutRetry() {
  testWidgets('failed shortcut save stays on the form and retry opens operations', (tester) async {
    final app = _serviceHistoryApp();
    final repo = app.serviceRepo as InMemoryServiceRepo;
    final operations = app.operationRepo as InMemoryOperationRepo;
    final vehicle = samples.fourRunner;
    final form = ServiceFormRobot(tester);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await GarageRobot(tester).tapVehicleNewService(vehicle.id);
    await form.enterOdometer('42');
    final pending = repo.pauseNextCreate();
    await form.saveForm();

    expect(findServiceFormScreen, findsOneWidget);
    expect(operations.listCalls, 0);
    pending.completeError(Exception('Network error'));
    await tester.pumpAndSettle();
    expect(form.findSaveError, findsOneWidget);
    expect(_location(tester, findServiceFormScreen), '/vehicles/${vehicle.id}/services/new');
    expect(operations.listCalls, 0);
    await form.saveForm(pump: .settle);

    expect(findOperationScreen, findsOneWidget);
    expect(OperationRobot(tester).selectedService, same(repo.services.values.single));
    expect(OperationRobot(tester).vehicleNameText.data, vehicle.name);
    expect((app.vehicleRepo as InMemoryVehicleRepo).listCalls, 1);
  });
}

Future<String> _retryAfterLostResponse(
  WidgetTester tester,
  InMemoryServiceRepo repo,
  Vehicle vehicle,
) async {
  final form = ServiceFormRobot(tester);
  final initialLoads = repo.listCalls;
  await form.enterOdometer('42');
  await form.enterDetails('Oil change');
  final pending = repo.pauseNextCreate();
  await form.saveForm();

  final id = repo.createIds.single;
  repo.services[id] = Service(
    id,
    vehicleId: vehicle.id,
    date: form.selectedDate!,
    odometer: 42,
    details: 'Oil change',
  );
  pending.completeError(Exception('Response lost'));
  await tester.pumpAndSettle();
  expect(repo.listCalls, initialLoads);
  await form.saveForm(pump: .settle);
  expect(repo.createIds, [id, id]);
  expect(_location(tester, findServiceFormScreen), '/vehicles/${vehicle.id}/services/new');
  return id;
}

void _testHistoryConflict() {
  testWidgets('a create conflict keeps the draft and history refreshes on return', (tester) async {
    final app = _serviceHistoryApp(services: [samples.fourRunnerTireService]);
    final repo = app.serviceRepo as InMemoryServiceRepo;
    final vehicle = samples.santaFe;
    final form = ServiceFormRobot(tester);
    final history = ServiceRobot(tester);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await GarageRobot(tester).tapVehicleMenuServices(vehicle.id);
    await history.tapNewService();

    final id = await _retryAfterLostResponse(tester, repo, vehicle);

    expect(
      find.text('This service may already be saved. Check the service history.'),
      findsOneWidget,
    );
    expect(_viewHistoryButton, findsNothing);
    expect(form.odometer, '42');
    expect(form.details, 'Oil change');
    expect(form.saveButton.enabled, isTrue);
    expect(repo.listCalls, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_location(tester, findServiceScreen), '/vehicles/${vehicle.id}/services');
    expect(history.findServiceCard(id), findsOneWidget);
    expect(history.findServiceCard(samples.fourRunnerTireService.id), findsNothing);
    expect(repo.listCalls, 2);
  });
}

void _testServiceEditLinks(Service next) {
  final service = samples.santaFeOilService;
  final historyPath = '/vehicles/${service.vehicleId}/services';
  final path = '$historyPath/${service.id}/edit';

  testWidgets('a direct link survives login and switches services when the URL changes', (
    tester,
  ) async {
    _setInitialLocation(tester, path);
    await tester.pumpWidget(_serviceHistoryApp(signedIn: false, services: [service, next]));
    await tester.pumpAndSettle();
    expect(findWelcomeScreen, findsOneWidget);
    await WelcomeRobot(tester).tapLoginButton(pump: .settle);
    final form = ServiceFormRobot(tester);
    expect(_location(tester, findServiceFormScreen), path);
    expect(form.details, service.details);

    await form.enterDetails('Unsaved');
    await _openLocation(tester, '$historyPath/${next.id}/edit');
    expect(form.details, next.details);
    expect(form.odometer, next.odometer.toString());
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_location(tester, findServiceScreen), historyPath);
  });

  testWidgets('a link under the wrong vehicle offers a way home', (tester) async {
    _setInitialLocation(tester, '/vehicles/${samples.fourRunner.id}/services/${service.id}/edit');
    await tester.pumpWidget(_serviceHistoryApp(services: [service]));
    await tester.pumpAndSettle();
    expect(findServiceFormScreen, findsNothing);
    expect(find.text('Service not found'), findsOneWidget);
    await tester.tap(_goHomeButton);
    await tester.pumpAndSettle();
    expect(_location(tester, findGarageScreen), '/');
  });

  testWidgets('a service deleted elsewhere disappears from history after Back', (tester) async {
    final app = _serviceHistoryApp(services: [service]);
    final history = ServiceRobot(tester);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await GarageRobot(tester).tapVehicleMenuServices(service.vehicleId);
    await app.serviceRepo.delete(service.id);
    await history.tapServiceMenuEdit(service.id);
    expect(find.text('Service not found'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_location(tester, findServiceScreen), historyPath);
    expect(history.findServiceCard(service.id), findsNothing);
  });
}

final _inspection = Service(
  'inspection',
  vehicleId: samples.santaFe.id,
  date: CalendarDate(2026, 11, 3),
  odometer: 121000,
  details: 'Check brakes and tires',
);

Future<InMemoryServiceRepo> _openServiceEditor(WidgetTester tester, Service service) async {
  final app = _serviceHistoryApp(services: [...samples.sampleServices, _inspection]);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  await GarageRobot(tester).tapVehicleMenuServices(service.vehicleId);
  await ServiceRobot(tester).tapServiceMenuEdit(service.id);
  expect(
    _location(tester, findServiceFormScreen),
    '/vehicles/${service.vehicleId}/services/${service.id}/edit',
  );
  return app.serviceRepo as InMemoryServiceRepo;
}

void _testEditService() {
  final inspection = _inspection;
  final historyPath = '/vehicles/${inspection.vehicleId}/services';
  _testServiceEditLinks(inspection);
  testWidgets('Edit opens the selected service prefilled and Back refreshes history', (
    tester,
  ) async {
    final repo = await _openServiceEditor(tester, inspection);
    final services = ServiceRobot(tester);
    final form = ServiceFormRobot(tester);
    expect(findServiceScreen, findsNothing);
    expect(find.text('Edit Service'), findsOneWidget);
    expect(form.selectedDate, equals(inspection.date));
    expect(form.odometer, equals(inspection.odometer.toString()));
    expect(form.details, equals(inspection.details));
    expect(form.mileageUnitLabel, equals(samples.santaFe.mileageUnit.name));
    await form.enterDetails('Unsaved edit');
    await repo.delete(samples.santaFeOilService.id);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findServiceFormScreen, findsNothing);
    expect(findServiceScreen, findsOneWidget);
    expect(_location(tester, findServiceScreen), historyPath);
    expect(services.findServiceCard(samples.santaFeOilService.id), findsNothing);
    expect(services.findServiceCard(inspection.id), findsOneWidget);
    expect(repo.listCalls, equals(2));
    expect(repo.updateCalls, equals(0));
    expect(repo.services[inspection.id], same(inspection));
  });

  _testSaveServiceEdits(inspection);
  _testFailedServiceEdit();
}

void _testSaveServiceEdits(Service inspection) {
  final historyPath = '/vehicles/${inspection.vehicleId}/services';
  testWidgets('saving edits reloads history and changes only the selected service', (tester) async {
    final repo = await _openServiceEditor(tester, inspection);
    final services = ServiceRobot(tester);
    final form = ServiceFormRobot(tester);
    await form.selectDayAndConfirm('13');
    await form.enterOdometer('123456');
    await form.enterDetails('Updated inspection');
    final refresh = repo.pauseNextList();

    await form.saveForm();
    await tester.pump(const Duration(seconds: 1));

    expect(findServiceFormScreen, findsNothing);
    expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsOneWidget);
    expect(repo.listCalls, equals(2));
    refresh.complete();
    await tester.pumpAndSettle();

    final updated = repo.services[inspection.id]!;
    expect(repo.updateCalls, equals(1));
    expect(repo.services, hasLength(3));
    expect(updated.vehicleId, equals(inspection.vehicleId));
    expect(updated.date, equals(CalendarDate(2026, 11, 13)));
    expect(updated.odometer, equals(123456));
    expect(updated.details, equals('Updated inspection'));
    expect(_location(tester, findServiceScreen), historyPath);
    expect(services.findServiceCard(samples.santaFeOilService.id), findsOneWidget);
    expect(find.text(updated.details), findsOneWidget);
    final updatedCard = services.findServiceCard(inspection.id);
    expect(
      find.descendant(of: updatedCard, matching: find.textContaining(' at 123,456 km')),
      findsOneWidget,
    );
    expect(find.descendant(of: updatedCard, matching: find.text(inspection.details)), findsNothing);
    expect(repo.services[samples.santaFeOilService.id], same(samples.santaFeOilService));
    expect(repo.services[samples.fourRunnerTireService.id], same(samples.fourRunnerTireService));
    expect(services.findServiceCard(samples.fourRunnerTireService.id), findsNothing);
  });
}

void _testFailedServiceEdit() {
  testWidgets('failed edits keep the form open and refresh history only after retry succeeds', (
    tester,
  ) async {
    final service = samples.fourRunnerTireService;
    final repo = await _openServiceEditor(tester, service);
    final services = ServiceRobot(tester);
    final form = ServiceFormRobot(tester);
    await form.enterDetails('Updated tire service');
    final pending = repo.pauseNextUpdate();

    await form.saveForm();
    pending.completeError(Exception('Network error'));
    await tester.pumpAndSettle();

    expect(findServiceFormScreen, findsOneWidget);
    expect(
      _location(tester, findServiceFormScreen),
      '/vehicles/${service.vehicleId}/services/${service.id}/edit',
    );
    expect(form.findSaveError, findsOneWidget);
    expect(form.details, equals('Updated tire service'));
    expect(repo.listCalls, equals(1));
    expect(repo.services[service.id], same(service));

    await form.saveForm(pump: .settle);

    expect(findServiceFormScreen, findsNothing);
    expect(findServiceScreen, findsOneWidget);
    expect(repo.listCalls, equals(2));
    expect(repo.updateCalls, equals(2));
    expect(_location(tester, findServiceScreen), '/vehicles/${service.vehicleId}/services');
    expect(services.findServiceCard(service.id), findsOneWidget);
    expect(find.textContaining(' at 45,000 mi'), findsOneWidget);
    expect(find.text('Updated tire service'), findsOneWidget);
  });
}

void _testServiceOdometer() {
  testWidgets('editing a service refreshes the odometer used by due schedules', (tester) async {
    final date = CalendarDate(2009, 10, 14);
    Vehicle vehicleWithReading(int value) => Vehicle(
      'vehicle-id',
      name: 'Civic',
      manufactureDate: CalendarDate(2008),
      mileageUnit: .km,
      odometer: Odometer(date: date, value: value),
    );
    final vehicle = vehicleWithReading(20000);
    final service = Service(
      'service-id',
      vehicleId: vehicle.id,
      date: date,
      odometer: 20000,
      details: '',
    );
    final app = _serviceHistoryApp(vehicles: [vehicle], services: [service]);
    final vehicles = app.vehicleRepo as InMemoryVehicleRepo;
    (app.scheduleRepo as InMemoryScheduleRepo).schedules['oil'] = Schedule(
      id: 'oil',
      vehicleId: vehicle.id,
      name: 'Oil change',
      intervalDistance: 5000,
      intervalMonths: null,
      details: '',
      nextDue: (date: null, odometer: 20200),
    );

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('Oil change — due in 200 km'), findsOneWidget);

    await GarageRobot(tester).tapVehicleMenuServices(vehicle.id);
    expect(_location(tester, findServiceScreen), '/vehicles/${vehicle.id}/services');
    await ServiceRobot(tester).tapServiceMenuEdit(service.id);
    final form = ServiceFormRobot(tester);
    await form.enterOdometer('20300');
    await form.saveForm(pump: .settle);
    vehicles.vehicles[vehicle.id] = vehicleWithReading(20300);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Oil change — due in 200 km'), findsNothing);
    expect(find.text('Oil change — overdue by 100 km'), findsOneWidget);
  });
}

void _testShortcutHistory() {
  for (final vehicle in samples.sampleVehicles) {
    testWidgets('saves a new service for ${vehicle.name} and opens its operations', (tester) async {
      final app = _serviceHistoryApp();
      final vehicles = app.vehicleRepo as InMemoryVehicleRepo;
      final serviceRepo = app.serviceRepo as InMemoryServiceRepo;
      final operationRepo = app.operationRepo as InMemoryOperationRepo;
      final garage = GarageRobot(tester);
      final form = ServiceFormRobot(tester);
      final services = ServiceRobot(tester);
      final operations = OperationRobot(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await garage.tapVehicleNewService(vehicle.id);
      expect(_location(tester, findServiceFormScreen), '/vehicles/${vehicle.id}/services/new');
      final date = form.selectedDate;
      await form.enterOdometer('12345');
      await form.enterDetails('  Shortcut service  ');

      await form.saveForm(pump: .settle);

      expect(findServiceFormScreen, findsNothing);
      expect(findGarageScreen, findsNothing);
      expect(findOperationScreen, findsOneWidget);
      expect(vehicles.listCalls, equals(1));
      final created = serviceRepo.services.values.single;
      expect(created.vehicleId, equals(vehicle.id));
      expect(created.date, equals(date));
      expect(created.odometer, equals(12345));
      expect(created.details, equals('Shortcut service'));
      expect(operations.selectedService, same(created));
      expect(operations.vehicleNameText.data, equals(vehicle.name));
      expect(operationRepo.listCalls, equals(1));
      expect(serviceRepo.listCalls, equals(0));

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(findOperationScreen, findsNothing);
      expect(findServiceFormScreen, findsNothing);
      expect(findGarageScreen, findsOneWidget);
      for (final sample in samples.sampleVehicles) {
        expect(garage.findVehicleCard(sample.id), findsOneWidget);
      }
      expect(vehicles.listCalls, equals(2));

      await garage.tapVehicleMenuServices(vehicle.id);

      expect(_location(tester, findServiceScreen), '/vehicles/${vehicle.id}/services');
      expect(services.findServiceCard(created.id), findsOneWidget);
      expect(find.text('Shortcut service'), findsOneWidget);
    });
  }
}

void _testShortcutConflict() {
  final vehicle = samples.fourRunner;
  final historyPath = '/vehicles/${vehicle.id}/services';
  Future<String> openHistory(WidgetTester tester) async {
    final app = _serviceHistoryApp();
    final repo = app.serviceRepo as InMemoryServiceRepo;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await GarageRobot(tester).tapVehicleNewService(vehicle.id);

    final id = await _retryAfterLostResponse(tester, repo, vehicle);
    expect(findOperationScreen, findsNothing);
    expect(repo.listCalls, 0);

    await tester.tap(_viewHistoryButton);
    await tester.pumpAndSettle();
    expect(_location(tester, findServiceScreen), historyPath);
    expect(ServiceRobot(tester).findServiceCard(id), findsOneWidget);
    expect(repo.listCalls, 1);
    expect((app.operationRepo as InMemoryOperationRepo).listCalls, 0);
    return id;
  }

  Future<void> backToDraft(WidgetTester tester) async {
    expect(_location(tester, findServiceScreen), historyPath);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final form = ServiceFormRobot(tester);
    expect(_location(tester, findServiceFormScreen), '$historyPath/new');
    expect(form.odometer, '42');
    expect(form.details, 'Oil change');
  }

  testWidgets('View history opens fresh history and Back restores the shortcut draft', (
    tester,
  ) async {
    await openHistory(tester);
    await backToDraft(tester);
  });

  testWidgets('View history keeps the shortcut draft when another service form is cancelled', (
    tester,
  ) async {
    await openHistory(tester);
    await ServiceRobot(tester).tapNewService();
    expect(_location(tester, findServiceFormScreen), '$historyPath/new');
    expect(ServiceFormRobot(tester).details, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await backToDraft(tester);
  });

  testWidgets('View history keeps the shortcut draft when the saved service is edited', (
    tester,
  ) async {
    final id = await openHistory(tester);
    await ServiceRobot(tester).tapServiceMenuEdit(id);
    expect(_location(tester, findServiceFormScreen), '$historyPath/$id/edit');
    final form = ServiceFormRobot(tester);
    await form.enterDetails('Edited in history');
    await form.saveForm(pump: .settle);
    expect(find.text('Edited in history'), findsOneWidget);
    await backToDraft(tester);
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

    await serviceRepo.delete(samples.fourRunnerTireService.id);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findServiceScreen, findsOneWidget);
    expect(services.findServiceCard(samples.fourRunnerTireService.id), findsNothing);
    expect(serviceRepo.listCalls, equals(2));
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(findGarageScreen, findsOneWidget);
    expect(vehicleRepo.listCalls, equals(2));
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
