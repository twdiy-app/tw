import 'package:app/app/session_controller.dart';

const garagePath = '/';
const loginPath = '/login';
const newVehiclePath = '/vehicles/new';
const editVehicleRouteName = 'editVehicle';
const editVehiclePath = '/vehicles/:vehicleId/edit';
const serviceHistoryRouteName = 'serviceHistory';
const serviceHistoryPath = '/vehicles/:vehicleId/services';
const newServiceRouteName = 'newService';
const editServiceRouteName = 'editService';

bool _isProtected(Uri uri) => switch (uri.pathSegments) {
  ['vehicles', final id, 'edit' || 'services'] => id.isNotEmpty,
  ['vehicles', final id, 'services', 'new'] => id.isNotEmpty,
  ['vehicles', final vehicleId, 'services', final serviceId, 'edit'] =>
    vehicleId.isNotEmpty && serviceId.isNotEmpty,
  _ => uri.path == garagePath || uri.path == newVehiclePath,
};

String? sessionRedirect(SessionState session, Uri uri) => switch ((session, uri.path)) {
  (SignedOut(), _) when _isProtected(uri) => _loginLocation(uri),
  (SignedIn(), loginPath) => _destination(uri),
  _ => null,
};

String _loginLocation(Uri destination) {
  final from = destination.toString();
  if (from == garagePath) return loginPath;
  return Uri(path: loginPath, queryParameters: {'from': from}).toString();
}

String _destination(Uri login) {
  final from = login.queryParameters['from'];
  if (from == null) return garagePath;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority || !uri.hasAbsolutePath) {
    return garagePath;
  }
  return _isProtected(uri) ? uri.toString() : garagePath;
}
