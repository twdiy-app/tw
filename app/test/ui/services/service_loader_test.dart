import 'dart:async';

import 'package:app/app/service_repo.dart';
import 'package:app/testing/samples.dart' as samples;
import 'package:app/ui/services/service_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/model.dart';

class _ServiceRepo extends Mock implements ServiceRepo;

void main() {
  testWidgets('a failed service lookup can be retried for the same vehicle', (tester) async {
    final service = samples.santaFeOilService;
    final repo = _ServiceRepo();
    Future<Service?> lookup() => repo.findById(service.id, vehicleId: service.vehicleId);
    final pending = Completer<Service?>();
    when(lookup).thenAnswer((_) => pending.future);
    await tester.pumpWidget(
      MaterialApp(
        home: ServiceLoader(
          vehicleId: service.vehicleId,
          serviceId: service.id,
          repo: repo,
          onHome: () {},
          builder: (service) => Text(service.details),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    pending.completeError(Exception('Offline'));
    await tester.pumpAndSettle();
    expect(find.byKey(ServiceLoader.homeButtonKey), findsOneWidget);

    when(lookup).thenAnswer((_) async => service);
    await tester.tap(find.byKey(ServiceLoader.retryButtonKey));
    await tester.pumpAndSettle();
    expect(find.text(service.details), findsOneWidget);
  });
}
