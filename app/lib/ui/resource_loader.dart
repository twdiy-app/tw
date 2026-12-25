import 'package:app/ui/error_retry_view.dart';
import 'package:app/ui/loading_view.dart';
import 'package:app/ui/not_found_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Key the loader by the repository and IDs so a new lookup replaces the previous page state.
class const ResourceLoader<T extends Object>({
  required super.key,
  required final Future<T?> Function() load,
  required final Widget Function(T) builder,
  required final VoidCallback onHome,
  final VoidCallback? onMissing,
  required final String errorMessage,
  required final String notFoundMessage,
  required final Key loadingIndicatorKey,
  required final Key errorTextKey,
  required final Key retryButtonKey,
  required final Key homeButtonKey,
}) extends StatefulWidget {
  @override
  State<ResourceLoader<T>> createState() => _ResourceLoaderState<T>();
}

class _ResourceLoaderState<T extends Object> extends State<ResourceLoader<T>> {
  late Future<T?> _result;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final loadId = ++_loadId;
    _result = widget.load().then((item) {
      if (item == null && mounted && loadId == _loadId) widget.onMissing?.call();
      return item;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T?>(
    future: _result,
    builder: (_, snapshot) {
      if (snapshot.connectionState != .done) {
        return Scaffold(body: LoadingView(indicatorKey: widget.loadingIndicatorKey));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: ErrorRetryView(
            message: widget.errorMessage,
            errorTextKey: widget.errorTextKey,
            retryButtonKey: widget.retryButtonKey,
            onRetry: () => setState(_load),
            secondaryAction: TextButton(
              key: widget.homeButtonKey,
              onPressed: widget.onHome,
              child: const Text('Go home'),
            ),
          ),
        );
      }
      final item = snapshot.data;
      if (item == null) {
        return NotFoundScreen(message: widget.notFoundMessage, onHome: widget.onHome);
      }
      return widget.builder(item);
    },
  );
}
