import 'package:app/app/app.dart';
import 'package:app/data/auth/api_client_adapter.dart';
import 'package:app/data/auth/backend_auth_service.dart';
import 'package:app/data/auth/login_window/open_login_window.dart';
import 'package:app/data/backend_operation_repo.dart';
import 'package:app/data/backend_schedule_repo.dart';
import 'package:app/data/backend_service_repo.dart';
import 'package:app/data/backend_user_repo.dart';
import 'package:app/data/backend_vehicle_repo.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:http/http.dart' as http;
import 'package:http_interop_http/http_interop_http.dart';
import 'package:json_api/routing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  usePathUrlStrategy();
  const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://api.twdiy.app/api/v0');
  final baseUri = Uri.parse(apiUrl);
  final twApiClient = TwApiClient(StandardUriDesign(baseUri), http.Client().sendInterop);
  final app = TwApp(
    authService: BackendAuthService(
      authApi: ApiClientAdapter(
        twApiClient,
        preferences: SharedPreferencesAsync(),
        baseUri: baseUri,
      ),
      newWindow: openLoginWindow,
    ),
    userRepo: BackendUserRepo(twApiClient),
    scheduleRepo: BackendScheduleRepo(twApiClient),
    serviceRepo: BackendServiceRepo(twApiClient),
    operationRepo: BackendOperationRepo(twApiClient),
    vehicleRepo: BackendVehicleRepo(twApiClient),
  );
  runApp(app);
}
