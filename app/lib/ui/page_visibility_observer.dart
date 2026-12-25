import 'package:material_ui/material_ui.dart';

class PageVisibilityObserver extends NavigatorObserver with ChangeNotifier {
  PageRoute<dynamic>? _visible;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute is! PageRoute || topRoute == _visible) return;
    _visible = topRoute;
    notifyListeners();
  }
}

mixin RefreshOnVisible<T extends StatefulWidget> on State<T> {
  PageVisibilityObserver? _observer;
  ModalRoute<dynamic>? _route;

  void onVisible();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route == route) return;
    _observer?.removeListener(_onPageChanged);
    _route = route;
    _observer = Navigator.of(context).widget.observers
        .whereType<PageVisibilityObserver>()
        .firstOrNull;
    _observer?.addListener(_onPageChanged);
    if (route?.isCurrent == true) onVisible();
  }

  void _onPageChanged() {
    if (_observer?._visible != _route) return;
    // A form can pop and immediately open the next page in the same frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _observer?._visible == _route) onVisible();
    });
  }

  @override
  void dispose() {
    _observer?.removeListener(_onPageChanged);
    super.dispose();
  }
}
