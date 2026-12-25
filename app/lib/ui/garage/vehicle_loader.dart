import 'package:app/app/vehicle_repo.dart';
import 'package:app/ui/resource_loader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';

class const VehicleLoader({
  super.key,
  required final String vehicleId,
  required final VehicleRepo repo,
  required final VoidCallback onHome,
  final VoidCallback? onMissing,
  required final Widget Function(Vehicle vehicle) builder,
}) extends StatelessWidget {
  static const retryButtonKey = ValueKey('vehicle-load-retry');
  static const homeButtonKey = ValueKey('vehicle-load-home');

  @override
  Widget build(BuildContext context) => ResourceLoader<Vehicle>(
    key: ValueKey((repo, vehicleId)),
    load: () => repo.findById(vehicleId),
    builder: builder,
    onHome: onHome,
    onMissing: onMissing,
    errorMessage: 'Could not load the vehicle.',
    notFoundMessage: 'Vehicle not found',
    loadingIndicatorKey: const ValueKey('vehicle-loading'),
    errorTextKey: const ValueKey('vehicle-load-error'),
    retryButtonKey: retryButtonKey,
    homeButtonKey: homeButtonKey,
  );
}
