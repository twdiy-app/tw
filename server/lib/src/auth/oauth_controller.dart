import 'dart:convert';

import 'package:http_interop/http_interop.dart';
import 'package:server/src/auth/oauth/oauth.dart';
import 'package:server/src/auth/sessions_dao.dart';
import 'package:server/src/http/responses.dart';
import 'package:server/src/users/users_dao.dart';

class OAuthController(final OAuth oauth, final SessionsDAO sessionsDAO, final UsersDAO usersDAO) {
  Future<Response> finishOAuth(Request request) async {
    final session = await oauth.finishAuthentication(request.uri.queryParameters);
    if (session == null) {
      return plain(400, 'Invalid OAuth callback.');
    }
    final user = await usersDAO.createOrUpdate(email: session.email, name: session.name);
    final linkedSession = await sessionsDAO.linkUserByNonce(nonce: session.nonce, userId: user.id);
    if (linkedSession == null) {
      return plain(400, 'Invalid OAuth callback.');
    }

    return Response(
      200,
      Body.text(_successPage(session.name)),
      Headers()..addAll({
        'Content-Type': ['text/html; charset=utf-8'],
      }),
    );
  }
}

String _successPage(String name) =>
    '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Signed in</title>
</head>
<body>
  <p>Thank you, ${const HtmlEscape(HtmlEscapeMode.element).convert(name)}, you may close this page.</p>
  <script>
    window.close();
  </script>
</body>
</html>
''';
