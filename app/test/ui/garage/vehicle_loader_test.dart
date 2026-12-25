import 'dart:async';

import 'package:app/app/vehicle_repo.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:app/ui/garage/vehicle_loader.dart';
import 'package:app/ui/not_found_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/model.dart';

class _VehicleRepo extends Mock implements VehicleRepo;

void main() {
  final vehicle = samples.santaFe;
  late VehicleRepo repo;

  setUp(() => repo = _VehicleRepo());

  Future<Vehicle?> lookup() => repo.findById(vehicle.id);

  Widget app(String id, {VoidCallback? onHome}) => MaterialApp(
    home: VehicleLoader(
      vehicleId: id,
      repo: repo,
      onHome: onHome ?? () {},
      builder: (vehicle) => Text(vehicle.name),
    ),
  );

  testWidgets('shows progress until the requested vehicle loads', (tester) async {
    final pending = Completer<Vehicle?>();
    when(lookup).thenAnswer((_) => pending.future);
    await tester.pumpWidget(app(vehicle.id));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    pending.complete(vehicle);
    await tester.pumpAndSettle();
    expect(find.text(vehicle.name), findsOneWidget);
  });

  testWidgets('offers a way home when the vehicle is missing', (tester) async {
    when(() => repo.findById('missing')).thenAnswer((_) async => null);
    var wentHome = false;
    await tester.pumpWidget(app('missing', onHome: () => wentHome = true));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle not found'), findsOneWidget);
    await tester.tap(find.byKey(NotFoundScreen.homeButtonKey));
    expect(wentHome, isTrue);
  });

  Future<void> showFailedLookup(WidgetTester tester, {VoidCallback? onHome}) async {
    when(lookup).thenAnswer((_) async => throw Exception('Offline'));
    await tester.pumpWidget(app(vehicle.id, onHome: onHome));
    await tester.pumpAndSettle();
  }

  testWidgets('a failed lookup offers Go home alongside Retry', (tester) async {
    var wentHome = false;
    await showFailedLookup(tester, onHome: () => wentHome = true);

    expect(find.byKey(VehicleLoader.retryButtonKey), findsOneWidget);
    await tester.tap(find.byKey(VehicleLoader.homeButtonKey));
    expect(wentHome, isTrue);
  });

  testWidgets('a failed lookup can be retried', (tester) async {
    await showFailedLookup(tester);

    when(lookup).thenAnswer((_) async => vehicle);
    await tester.tap(find.byKey(VehicleLoader.retryButtonKey));
    await tester.pumpAndSettle();
    expect(find.text(vehicle.name), findsOneWidget);
  });

  testWidgets('a late response cannot replace a newly selected vehicle', (tester) async {
    final pending = Completer<Vehicle?>();
    final next = samples.fourRunner;
    when(lookup).thenAnswer((_) => pending.future);
    when(() => repo.findById(next.id)).thenAnswer((_) async => next);
    await tester.pumpWidget(app(vehicle.id));
    await tester.pumpWidget(app(next.id));
    await tester.pumpAndSettle();

    pending.complete(vehicle);
    await tester.pumpAndSettle();
    expect(find.text(next.name), findsOneWidget);
  });
}
