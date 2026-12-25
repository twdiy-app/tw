import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';
import 'package:shared/time.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:app/testing/stub.dart';
import 'package:app/ui/services/service_screen.dart';

import '../../robots.dart';
import '../test_dependencies.dart';

void main() {
  group('ServiceScreen', () {
    testWidgets('shows only the selected vehicle services after loading', (tester) async {
      final harness = Harness(
        vehicle: samples.santaFe,
        initialServices: samples.sampleServices,
        initialOperations: samples.sampleOperations,
      );
      final pending = harness.repo.pauseNextList();
      await harness.pumpScreen(tester);

      expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsOneWidget);
      expect(find.text(samples.santaFe.name), findsOneWidget);
      expect(find.byKey(ServiceScreen.serviceKey(samples.santaFeOilService.id)), findsNothing);

      pending.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsNothing);
      expectServicesVisible(tester, [samples.santaFeOilService]);
      expect(find.textContaining(' at 120,000 km'), findsOneWidget);
      expect(find.text('•'), findsNWidgets(2));
      expect(find.text(samples.oilChangeOperation.name), findsOneWidget);
      expect(find.text(samples.brakeInspectionOperation.name), findsOneWidget);
      expect(find.text(samples.tireRotationOperation.name), findsNothing);
      expect(harness.operationRepo.listCalls, isZero);
      expect(find.byKey(ServiceScreen.serviceKey(samples.fourRunnerTireService.id)), findsNothing);
    });

    testWidgets('rebuilding does not reload services', (tester) async {
      final harness = Harness(vehicle: samples.santaFe, initialServices: samples.sampleServices);
      await harness.pumpLoadedScreen(tester);
      expect(harness.repo.listCalls, equals(1));

      await harness.pumpLoadedScreen(tester);

      expect(harness.repo.listCalls, equals(1));
      expectServicesVisible(tester, [samples.santaFeOilService]);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('shows an empty state when the vehicle has no services', (tester) async {
      final harness = Harness(
        vehicle: samples.santaFe,
        initialServices: [samples.fourRunnerTireService],
      );
      await harness.pumpLoadedScreen(tester);

      expect(find.byKey(ServiceScreen.emptyTextKey), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
      expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsNothing);
    });

    testWidgets('failed loading shows an error and can be retried', (tester) async {
      final harness = Harness(vehicle: samples.fourRunner, initialServices: samples.sampleServices);
      final services = ServiceRobot(tester);
      final pending = harness.repo.pauseNextList();
      await harness.pumpScreen(tester);

      pending.completeError(Exception('Network error'));
      await tester.pumpAndSettle();

      expect(find.byKey(ServiceScreen.errorTextKey), findsOneWidget);
      expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsNothing);
      expect(find.byKey(ServiceScreen.emptyTextKey), findsNothing);

      final retry = harness.repo.pauseNextList();
      await services.tapRetry();
      expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsOneWidget);

      retry.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(ServiceScreen.errorTextKey), findsNothing);
      expectServicesVisible(tester, [samples.fourRunnerTireService]);
      expect(find.textContaining(' at 45,000 mi'), findsOneWidget);
      expect(services.findServiceCard(samples.santaFeOilService.id), findsNothing);
      expect(harness.repo.listCalls, equals(2));
    });

    group('Operations', () {
      for (final service in samples.sampleServices) {
        testWidgets('tapping ${service.id} opens its operations and Back preserves history', (
          tester,
        ) async {
          final vehicle = samples.sampleVehicles.singleWhere(
            (vehicle) => vehicle.id == service.vehicleId,
          );
          final otherService = Service(
            'other-service',
            vehicleId: vehicle.id,
            date: CalendarDate(2020),
            odometer: 1000,
            details: 'Other service',
          );
          final otherOperation = Operation(
            'other-operation',
            serviceId: otherService.id,
            name: 'Other work',
            details: '',
          );
          final harness = Harness(
            vehicle: vehicle,
            initialServices: [otherService, ...samples.sampleServices],
            initialOperations: [otherOperation, ...samples.sampleOperations],
          );
          final services = ServiceRobot(tester);
          final operations = OperationRobot(tester);
          await harness.pumpLoadedScreen(tester);

          await services.tapServiceCard(service.id);

          expect(findOperationScreen, findsOneWidget);
          expect(findServiceScreen, findsNothing);
          expect(operations.vehicleNameText.data, equals(vehicle.name));
          final localizations = MaterialLocalizations.of(
            tester.element(operations.findServiceDateText),
          );
          expect(
            operations.serviceDateText.data,
            contains(localizations.formatShortDate(service.date.toLocalDateTime())),
          );
          for (final operation in samples.sampleOperations) {
            expect(
              operations.findOperationCard(operation.id),
              operation.serviceId == service.id ? findsOneWidget : findsNothing,
            );
          }
          expect(operations.findOperationCard(otherOperation.id), findsNothing);
          expect(harness.operationRepo.listCalls, equals(1));
          expect(harness.repo.listCalls, equals(1));

          await tester.pageBack();
          await tester.pumpAndSettle();

          expect(findOperationScreen, findsNothing);
          expect(findServiceScreen, findsOneWidget);
          expectServicesVisible(tester, [otherService, service]);
          expect(harness.repo.listCalls, equals(1));
          expect(harness.operationRepo.listCalls, equals(1));
        });
      }
    });

    for (final fails in [false, true]) {
      testWidgets('can leave while a request later ${fails ? 'fails' : 'succeeds'}', (
        tester,
      ) async {
        final harness = Harness(vehicle: samples.santaFe);
        final pending = harness.repo.pauseNextList();
        await harness.pumpScreen(tester);

        await tester.pumpWidget(const SizedBox());
        if (fails) {
          pending.completeError(Exception('Network error'));
        } else {
          pending.complete();
        }
        await tester.pump();

        expect(tester.takeException(), isNull);
      });
    }
  });
  _testServiceChanges();
}

void _testServiceChanges() {
  group('ServiceScreen changes', () {
    group('Deletion', () {
      for (final dismiss in [false, true]) {
        testWidgets(
          '${dismiss ? 'dismissing' : 'cancelling'} confirmation preserves history without a request',
          (tester) async {
            final vehicle = dismiss ? samples.santaFe : samples.fourRunner;
            final service = dismiss ? samples.santaFeOilService : samples.fourRunnerTireService;
            final harness = Harness(vehicle: vehicle, initialServices: samples.sampleServices);
            final services = ServiceRobot(tester);
            await harness.pumpLoadedScreen(tester);

            await services.tapServiceMenuDelete(service.id);

            expect(services.findDeleteConfirmation, findsOneWidget);
            expect(harness.repo.deleteCalls, equals(0));
            if (dismiss) {
              await services.dismissServiceDeletion();
            } else {
              await services.cancelServiceDeletion();
            }

            expect(services.findDeleteConfirmation, findsNothing);
            expectServicesVisible(tester, [service]);
            expect(harness.repo.services, hasLength(2));
            expect(harness.repo.services[service.id], same(service));
            expect(harness.repo.deleteCalls, equals(0));
            expect(harness.repo.listCalls, equals(1));
          },
        );
      }

      testWidgets('confirmed deletion removes only the selected service and reloads history', (
        tester,
      ) async {
        final inspection = Service(
          'inspection',
          vehicleId: samples.santaFe.id,
          date: CalendarDate(2026, 11, 3),
          odometer: 121000,
          details: 'Inspection',
        );
        final harness = Harness(
          vehicle: samples.santaFe,
          initialServices: [...samples.sampleServices, inspection],
        );
        final services = ServiceRobot(tester);
        final pending = harness.repo.pauseNextDelete();
        await harness.pumpLoadedScreen(tester);
        await services.tapServiceMenuDelete(inspection.id);

        expect(find.text('Delete this service? This cannot be undone.'), findsOneWidget);
        await services.confirmServiceDeletion(pump: .frame);

        expect(harness.repo.deleteCalls, equals(1));
        expect(harness.repo.services, hasLength(3));
        expect(harness.repo.listCalls, equals(1));
        final refresh = harness.repo.pauseNextList();
        pending.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        expect(services.findDeleteConfirmation, findsNothing);
        expect(harness.repo.listCalls, equals(2));
        expect(find.byKey(ServiceScreen.loadingIndicatorKey), findsOneWidget);
        refresh.complete();
        await tester.pumpAndSettle();

        expect(services.findServiceCard(inspection.id), findsNothing);
        expectServicesVisible(tester, [samples.santaFeOilService]);
        expect(harness.repo.services, hasLength(2));
        expect(
          harness.repo.services[samples.santaFeOilService.id],
          same(samples.santaFeOilService),
        );
        expect(
          harness.repo.services[samples.fourRunnerTireService.id],
          same(samples.fourRunnerTireService),
        );
        expect(services.findServiceCard(samples.fourRunnerTireService.id), findsNothing);
        expect(services.findDeleteError, findsNothing);
      });

      testWidgets('deleting the final service shows the empty state', (tester) async {
        final service = samples.santaFeOilService;
        final harness = Harness(vehicle: samples.santaFe, initialServices: [service]);
        final services = ServiceRobot(tester);
        await harness.pumpLoadedScreen(tester);
        await services.tapServiceMenuDelete(service.id);

        await services.confirmServiceDeletion();

        expect(services.findDeleteConfirmation, findsNothing);
        expect(findServiceScreen, findsOneWidget);
        expect(harness.repo.services, isEmpty);
        expect(services.findServiceCard(service.id), findsNothing);
        expect(find.byKey(ServiceScreen.emptyTextKey), findsOneWidget);
        expect(harness.repo.deleteCalls, equals(1));
        expect(harness.repo.listCalls, equals(2));
      });

      for (final deleted in [false, true]) {
        testWidgets('deletion error reconciles a ${deleted ? 'deleted' : 'retained'} service', (
          tester,
        ) async {
          final service = samples.santaFeOilService;
          final harness = Harness(vehicle: samples.santaFe, initialServices: [service]);
          final services = ServiceRobot(tester);
          final pending = harness.repo.pauseNextDelete();
          await harness.pumpLoadedScreen(tester);
          await services.tapServiceMenuDelete(service.id);
          await services.confirmServiceDeletion(pump: .frame);
          expect(harness.repo.listCalls, equals(1));

          if (deleted) {
            // Simulate a committed deletion whose response was lost.
            harness.repo.services.remove(service.id);
          }
          pending.completeError(Exception('Network error'));
          await tester.pumpAndSettle();

          expect(services.findDeleteError, findsOneWidget);
          expect(harness.repo.deleteCalls, equals(1));
          expect(harness.repo.listCalls, equals(2));
          if (deleted) {
            expect(services.findServiceCard(service.id), findsNothing);
            expect(find.byKey(ServiceScreen.emptyTextKey), findsOneWidget);
          } else {
            expectServicesVisible(tester, [service]);
            expect(find.byKey(ServiceScreen.emptyTextKey), findsNothing);
          }
        });
      }

      for (final fails in [false, true]) {
        testWidgets('can leave while deletion later ${fails ? 'fails' : 'succeeds'}', (
          tester,
        ) async {
          final service = samples.santaFeOilService;
          final harness = Harness(vehicle: samples.santaFe, initialServices: [service]);
          final services = ServiceRobot(tester);
          final pending = harness.repo.pauseNextDelete();
          await harness.pumpLoadedScreen(tester);
          await services.tapServiceMenuDelete(service.id);
          await services.confirmServiceDeletion(pump: .frame);

          await tester.pumpWidget(const SizedBox());
          if (fails) {
            pending.completeError(Exception('Network error'));
          } else {
            pending.complete();
          }
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(harness.repo.deleteCalls, equals(1));
          expect(harness.repo.listCalls, equals(1));
        });
      }
    });
  });
}

void expectServicesVisible(WidgetTester tester, List<Service> services) {
  for (final service in services) {
    final card = find.byKey(ServiceScreen.serviceKey(service.id));
    expect(card, findsOneWidget);
    final localizations = MaterialLocalizations.of(tester.element(card));
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining(
          '${localizations.formatShortDate(service.date.toLocalDateTime())} at ',
        ),
      ),
      findsOneWidget,
    );
    if (service.details.isNotEmpty) {
      expect(find.descendant(of: card, matching: find.text(service.details)), findsOneWidget);
    }
  }
}

class Harness({
  required final Vehicle vehicle,
  Iterable<Service> initialServices = const [],
  final Iterable<Operation> _initialOperations = const [],
}) {
  final repo = InMemoryServiceRepo(initialServices: initialServices);
  late final operationRepo = InMemoryOperationRepo(
    initialOperations: _initialOperations,
    serviceRepo: repo,
  );

  Future<void> pumpScreen(WidgetTester tester) => tester.pumpWidget(
    testDependencies(
      serviceRepo: repo,
      operationRepo: operationRepo,
      child: MaterialApp(home: ServiceScreen(vehicle: vehicle)),
    ),
  );

  Future<void> pumpLoadedScreen(WidgetTester tester) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
  }
}
