import 'package:app/app/service_repo.dart';
import 'package:app/ui/resource_loader.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/model.dart';

class const ServiceLoader({
  super.key,
  required final String vehicleId,
  required final String serviceId,
  required final ServiceRepo repo,
  required final VoidCallback onHome,
  final VoidCallback? onMissing,
  required final Widget Function(Service service) builder,
}) extends StatelessWidget {
  static const retryButtonKey = ValueKey('service-load-retry');
  static const homeButtonKey = ValueKey('service-load-home');

  @override
  Widget build(BuildContext context) => ResourceLoader<Service>(
    key: ValueKey((repo, vehicleId, serviceId)),
    load: () => repo.findById(serviceId, vehicleId: vehicleId),
    builder: builder,
    onHome: onHome,
    onMissing: onMissing,
    errorMessage: 'Could not load the service.',
    notFoundMessage: 'Service not found',
    loadingIndicatorKey: const ValueKey('service-loading'),
    errorTextKey: const ValueKey('service-load-error'),
    retryButtonKey: retryButtonKey,
    homeButtonKey: homeButtonKey,
  );
}
