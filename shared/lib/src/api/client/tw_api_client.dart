import 'package:http_interop/http_interop.dart';
import 'package:json_api/client.dart';
import 'package:json_api/document.dart';
import 'package:json_api/query.dart';
import 'package:json_api/routing.dart';
import 'package:shared/model.dart';
import 'package:shared/src/api/resource_to_model.dart';
import 'package:shared/src/api/resource_type.dart';
import 'package:shared/time.dart';

part 'extensions/operations_api.dart';
part 'extensions/schedules_api.dart';
part 'extensions/services_api.dart';
part 'extensions/sessions_api.dart';
part 'extensions/users_api.dart';
part 'extensions/vehicles_api.dart';

class TwApiClient(UriDesign urlDesign, Handler handler) {
  this {
    _jsonApi = RoutingClient(urlDesign.uri, Client(_authenticated(handler)));
  }

  late final RoutingClient _jsonApi;

  /// Auth token
  String? token;

  Handler _authenticated(Handler inner) => (request) {
    final t = token;
    if (t != null) {
      request.headers['Authorization'] = ['Bearer $t'];
    }
    return inner(request);
  };
}

class InvalidResponse(final String message) implements Exception;
