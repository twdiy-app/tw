import 'package:app/app/session_controller.dart';

const garagePath = '/';
const loginPath = '/login';
const newVehiclePath = '/vehicles/new';

const _protectedPaths = {garagePath, newVehiclePath};

String? sessionRedirect(SessionState session, Uri uri) => switch ((session, uri.path)) {
  (SignedOut(), final path) when _protectedPaths.contains(path) => _loginLocation(uri),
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
  if (uri == null || uri.hasScheme || uri.hasAuthority || !_protectedPaths.contains(uri.path)) {
    return garagePath;
  }
  return uri.toString();
}
