import 'package:app/app/auth_service.dart';
import 'package:flutter/foundation.dart';
import 'package:shared/model.dart';

sealed class const SessionState();

final class const RestoringSession() extends SessionState;

final class const SessionRestoreFailed() extends SessionState;

final class const SignedOut() extends SessionState;

final class const SignedIn(final User user, {required final bool fromLogin}) extends SessionState;

class SessionController(final AuthService _auth) extends ChangeNotifier {
  SessionState _state = const RestoringSession();
  bool _disposed = false;

  SessionState get state => _state;

  Future<void> restore() async {
    _setState(const RestoringSession());
    final User? user;
    try {
      user = await _auth.restoreSession();
    } catch (_) {
      _setState(const SessionRestoreFailed());
      return;
    }
    _setState(user == null ? const SignedOut() : SignedIn(user, fromLogin: false));
  }

  Future<void> login() async {
    final user = await _auth.login();
    _setState(SignedIn(user, fromLogin: true));
  }

  Future<void> logout() async {
    _setState(const SignedOut());
    await _auth.logout();
  }

  void _setState(SessionState state) {
    if (_disposed || state == _state) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
