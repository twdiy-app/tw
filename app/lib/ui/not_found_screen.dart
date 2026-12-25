import 'package:material_ui/material_ui.dart';

class const NotFoundScreen({
  super.key,
  required final VoidCallback onHome,
  final String message = 'Page not found',
}) extends StatelessWidget {
  static const homeButtonKey = ValueKey('not-found-home');

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(message, style: Theme.of(context).textTheme.headlineSmall),
          FilledButton(key: homeButtonKey, onPressed: onHome, child: const Text('Go home')),
        ],
      ),
    ),
  );
}
