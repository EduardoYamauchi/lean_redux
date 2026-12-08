import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

late Store<AppState> store;

final navigatorKey = GlobalKey<NavigatorState>();

/// This example shows a route in the screen, all red.
/// When you tap the screen it will push a new route, all blue.
/// When you tap the screen again it will pop the blue route.
///
/// Navigation is done by dispatching a [NavigateAction] from the view-model,
/// which needs the navigator key set with [NavigateAction.setNavigatorKey].
void main() async {
  NavigateAction.setNavigatorKey(navigatorKey);
  store = Store<AppState>(initialState: AppState());
  runApp(const MyApp());
}

final routes = {
  '/': (BuildContext context) => const Page1Connector(),
  "/myRoute": (BuildContext context) => const Page2Connector(),
};

class AppState {}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreProvider<AppState>(
      store: store,
      child: MaterialApp(routes: routes, navigatorKey: navigatorKey),
    );
  }
}

/// The dumb-widget shown by both routes.
class ColoredPage extends StatelessWidget {
  const ColoredPage({
    super.key,
    required this.color,
    required this.text,
    required this.onChangePage,
  });

  final Color color;
  final String text;
  final VoidCallback onChangePage;

  @override
  Widget build(BuildContext context) => ElevatedButton(
    style: ElevatedButton.styleFrom(backgroundColor: color),
    onPressed: onChangePage,
    child: Text(text),
  );
}

/// This connector shows the first (red) route.
class Page1Connector extends StatelessWidget {
  const Page1Connector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Page1Vm>(
      vm: _Page1Factory.new,
      builder: (BuildContext context, _Page1Vm vm) => ColoredPage(
        color: Colors.red,
        text: "Tap me to push a new route!",
        onChangePage: vm.onChangePage,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Page1Factory extends VmFactory<AppState, Page1Connector, _Page1Vm> {
  @override
  _Page1Vm fromStore() => _Page1Vm(
    onChangePage: () => dispatch(NavigateAction.pushNamed("/myRoute")),
  );
}

/// The view-model holds the callback the dumb-widget needs.
class _Page1Vm extends Vm {
  _Page1Vm({required this.onChangePage});

  final VoidCallback onChangePage;
}

/// This connector shows the second (blue) route.
class Page2Connector extends StatelessWidget {
  const Page2Connector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Page2Vm>(
      vm: _Page2Factory.new,
      builder: (BuildContext context, _Page2Vm vm) => ColoredPage(
        color: Colors.blue,
        text: "Tap me to pop this route!",
        onChangePage: vm.onChangePage,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Page2Factory extends VmFactory<AppState, Page2Connector, _Page2Vm> {
  @override
  _Page2Vm fromStore() =>
      _Page2Vm(onChangePage: () => dispatch(NavigateAction.pop()));
}

/// The view-model holds the callback the dumb-widget needs.
class _Page2Vm extends Vm {
  _Page2Vm({required this.onChangePage});

  final VoidCallback onChangePage;
}
