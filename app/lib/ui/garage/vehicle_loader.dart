import 'package:app/app/vehicle_repo.dart';
import 'package:app/ui/error_retry_view.dart';
import 'package:app/ui/loading_view.dart';
import 'package:app/ui/not_found_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';

class const VehicleLoader({
  super.key,
  required final String vehicleId,
  required final VehicleRepo repo,
  required final VoidCallback onHome,
  required final Widget Function(Vehicle vehicle) builder,
}) extends StatefulWidget {
  @override
  State<VehicleLoader> createState() => _VehicleLoaderState();
}

class _VehicleLoaderState extends State<VehicleLoader> {
  late Future<Vehicle?> _vehicle;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _vehicle = widget.repo.findById(widget.vehicleId);
  }

  @override
  void didUpdateWidget(VehicleLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicleId != widget.vehicleId || oldWidget.repo != widget.repo) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Vehicle?>(
    future: _vehicle,
    builder: (_, snapshot) {
      if (snapshot.connectionState != .done) {
        return const Scaffold(body: LoadingView(indicatorKey: ValueKey('vehicle-loading')));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: ErrorRetryView(
            message: 'Could not load the vehicle.',
            errorTextKey: const ValueKey('vehicle-load-error'),
            retryButtonKey: const ValueKey('vehicle-load-retry'),
            onRetry: () => setState(_load),
            secondaryAction: TextButton(onPressed: widget.onHome, child: const Text('Go home')),
          ),
        );
      }
      final vehicle = snapshot.data;
      if (vehicle == null) {
        return NotFoundScreen(message: 'Vehicle not found', onHome: widget.onHome);
      }
      return widget.builder(vehicle);
    },
  );
}
