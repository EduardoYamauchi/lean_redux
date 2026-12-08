import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class AppState {}

/// Keeps the names of the routes currently in the navigator, bottom first.
class StackObserver extends NavigatorObserver {
  final List<Route<dynamic>> routes = [];

  List<String?> get names => routes.map((r) => r.settings.name).toList();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    routes[routes.indexOf(oldRoute!)] = newRoute!;
  }
}

Widget page(String name) => Scaffold(body: Text('page $name'));

MaterialPageRoute<Object?> route(String name, {Object? arguments}) =>
    MaterialPageRoute<Object?>(
      settings: RouteSettings(name: name, arguments: arguments),
      builder: (_) => page(name),
    );

late Store<AppState> store;
late StackObserver observer;
late GlobalKey<NavigatorState> navigatorKey;

NavigatorState get navigator => navigatorKey.currentState!;

/// Pumps an app whose navigator starts with the route "/", and then pushes
/// the routes with the given [names].
Future<void> pumpApp(
  WidgetTester tester, [
  List<String> names = const [],
]) async {
  store = Store<AppState>(initialState: AppState());
  observer = StackObserver();
  navigatorKey = GlobalKey<NavigatorState>();
  NavigateAction.setNavigatorKey(navigatorKey);

  await tester.pumpWidget(
    StoreProvider<AppState>(
      store: store,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [observer],
        onGenerateRoute: (settings) =>
            route(settings.name!, arguments: settings.arguments),
      ),
    ),
  );

  for (final name in names) {
    navigator.pushNamed(name);
  }
  await tester.pumpAndSettle();
}

Future<void> dispatch(
  WidgetTester tester,
  NavigateAction<AppState> action,
) async {
  store.dispatch(action);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('push pushes the route', (tester) async {
    await pumpApp(tester);
    final action = NavigateAction<AppState>.push(route('/a'));

    await dispatch(tester, action);

    expect(action.type, NavigateType.push);
    expect(observer.names, ['/', '/a']);
    expect(find.text('page /a'), findsOneWidget);
  });

  testWidgets(
    'popAndPushNamed pops with the result and pushes the named route',
    (tester) async {
      await pumpApp(tester);
      final popped = navigator.pushNamed<Object?>('/a');
      await tester.pumpAndSettle();

      final action = NavigateAction<AppState>.popAndPushNamed(
        '/b',
        result: 'done',
        arguments: 42,
      );
      await dispatch(tester, action);

      expect(action.type, NavigateType.popAndPushNamed);
      expect(await popped, 'done');
      expect(observer.names, ['/', '/b']);
      expect(observer.routes.last.settings.arguments, 42);
      expect(find.text('page /b'), findsOneWidget);
    },
  );

  testWidgets('pushReplacement replaces the top route, completing it', (
    tester,
  ) async {
    await pumpApp(tester);
    final replaced = navigator.pushNamed<Object?>('/a');
    await tester.pumpAndSettle();

    final action = NavigateAction<AppState>.pushReplacement(
      route('/b'),
      result: 'old',
    );
    await dispatch(tester, action);

    expect(action.type, NavigateType.pushReplacement);
    expect(await replaced, 'old');
    expect(observer.names, ['/', '/b']);
  });

  testWidgets('pushAndRemoveUntil removes routes until the predicate is true', (
    tester,
  ) async {
    await pumpApp(tester, ['/a', '/b']);

    final action = NavigateAction<AppState>.pushAndRemoveUntil(
      route('/c'),
      (route) => route.settings.name == '/',
    );
    await dispatch(tester, action);

    expect(action.type, NavigateType.pushAndRemoveUntil);
    expect(observer.names, ['/', '/c']);
    expect(find.text('page /c'), findsOneWidget);
  });

  testWidgets('replace replaces the given route', (tester) async {
    await pumpApp(tester, ['/a', '/b']);
    final oldRoute = observer.routes[1];

    final action = NavigateAction<AppState>.replace(
      oldRoute: oldRoute,
      newRoute: route('/x'),
    );
    await dispatch(tester, action);

    expect(action.type, NavigateType.replace);
    expect(observer.names, ['/', '/x', '/b']);
  });

  testWidgets('replaceRouteBelow replaces the route below the anchor', (
    tester,
  ) async {
    await pumpApp(tester, ['/a', '/b']);
    final anchorRoute = observer.routes[2];

    final action = NavigateAction<AppState>.replaceRouteBelow(
      anchorRoute: anchorRoute,
      newRoute: route('/x'),
    );
    await dispatch(tester, action);

    expect(action.type, NavigateType.replaceRouteBelow);
    expect(observer.names, ['/', '/x', '/b']);
  });

  testWidgets('popUntil pops until the predicate is true', (tester) async {
    await pumpApp(tester, ['/a', '/b', '/c']);

    final action = NavigateAction<AppState>.popUntil(
      (route) => route.settings.name == '/a',
    );
    await dispatch(tester, action);

    expect(action.type, NavigateType.popUntil);
    expect(observer.names, ['/', '/a']);
    expect(find.text('page /a'), findsOneWidget);
  });

  testWidgets(
    'popUntilRouteName with ifPrintRoutes prints each checked route',
    (tester) async {
      await pumpApp(tester, ['/a', '/b']);
      final printed = <String>[];

      final action = NavigateAction<AppState>.popUntilRouteName(
        '/a',
        ifPrintRoutes: true,
      );
      runZoned(
        () => store.dispatch(action),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      );
      await tester.pumpAndSettle();

      expect(action.type, NavigateType.popUntilRouteName);
      expect(printed, ['/b == /a (false)', '/a == /a (true)']);
      expect(observer.names, ['/', '/a']);
    },
  );

  testWidgets('popUntilRoute pops until the given route', (tester) async {
    await pumpApp(tester, ['/a', '/b', '/c']);
    final target = observer.routes[1];

    final action = NavigateAction<AppState>.popUntilRoute(target);
    await dispatch(tester, action);

    expect(action.type, NavigateType.popUntilRoute);
    expect(observer.names, ['/', '/a']);
  });

  testWidgets('removeRoute removes the given route', (tester) async {
    await pumpApp(tester, ['/a', '/b']);
    final target = observer.routes[1];

    final action = NavigateAction<AppState>.removeRoute(target);
    await dispatch(tester, action);

    expect(action.type, NavigateType.removeRoute);
    expect(observer.names, ['/', '/b']);
    expect(find.text('page /b'), findsOneWidget);
  });

  testWidgets('removeRouteBelow removes the route below the anchor', (
    tester,
  ) async {
    await pumpApp(tester, ['/a', '/b']);
    final anchorRoute = observer.routes[2];

    final action = NavigateAction<AppState>.removeRouteBelow(anchorRoute);
    await dispatch(tester, action);

    expect(action.type, NavigateType.removeRouteBelow);
    expect(observer.names, ['/', '/b']);
  });

  group('toString', () {
    test('describes the navigation', () {
      final shortRoute = route('/a');

      expect(
        NavigateAction<AppState>.push(shortRoute).toString(),
        endsWith('.push($shortRoute)'),
      );
      expect(
        NavigateAction<AppState>.popAndPushNamed('/b').toString(),
        endsWith('.popAndPushNamed(/b)'),
      );
      expect(
        NavigateAction<AppState>.pushReplacement(shortRoute).toString(),
        endsWith('.pushReplacement($shortRoute)'),
      );
    });

    test('uses the runtime type without generics for a route whose '
        'description is longer than 200 characters', () {
      final longRoute = route('/${'x' * 200}');

      expect(
        NavigateAction<AppState>.push(longRoute).toString(),
        endsWith('.push(MaterialPageRoute)'),
      );
      expect(
        NavigateAction<AppState>.removeRoute(longRoute).toString(),
        endsWith('.removeRoute(MaterialPageRoute)'),
      );
    });

    test('uses the runtime type for a result whose description is longer than '
        '200 characters', () {
      expect(
        NavigateAction<AppState>.pop('y' * 201).toString(),
        endsWith('.pop(String)'),
      );
    });
  });
}
