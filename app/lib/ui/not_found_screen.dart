import 'package:material_ui/material_ui.dart';

class const NotFoundScreen({super.key, required final VoidCallback onHome})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text('Page not found', style: Theme.of(context).textTheme.headlineSmall),
          FilledButton(onPressed: onHome, child: const Text('Go home')),
        ],
      ),
    ),
  );
}
