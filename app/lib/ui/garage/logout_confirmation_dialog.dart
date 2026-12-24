import 'package:material_ui/material_ui.dart';

class const LogoutConfirmationDialog({super.key}) extends StatelessWidget {
  static const cancelButtonKey = ValueKey('logout-confirmation-cancel');
  static const logoutButtonKey = ValueKey('logout-confirmation-logout');

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Log out?'),
    actions: [
      TextButton(
        key: cancelButtonKey,
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      TextButton(
        key: logoutButtonKey,
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('Log out'),
      ),
    ],
  );
}
