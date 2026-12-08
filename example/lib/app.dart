import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'actions/app_action.dart';
import 'screens/todo_detail/todo_detail.dart';
import 'screens/todo_list/todo_list_page.dart';
import 'services/todo_api.dart';
import 'state/app_state.dart';

/// The navigator that [NavigateAction] uses. `main` hands it over with
/// `NavigateAction.setNavigatorKey`.
final navigatorKey = GlobalKey<NavigatorState>();

/// Creates the store. `main` and the tests both use it, so they run the same
/// setup.
Store<AppState> createStore({
  required AppState initialState,
  required TodoApi api,
  Persistor<AppState>? persistor,
  InternetChecker? internetChecker,
}) {
  final store = Store<AppState>(
    initialState: initialState,
    // Actions reach the services through `env`, so tests can pass fakes.
    environment: Services(api: api),
    persistor: persistor,
    globalWrapError: AppWrapError(),
    // Tests pass their own. The default asks the device's network interfaces.
    internetChecker: internetChecker,
  );

  // The "No internet" demo switch. `null` means: ask the device.
  store.forceInternetOnOffSimulation = () =>
      store.state.demo.offline ? false : null;

  return store;
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key, required this.store});

  final Store<AppState> store;

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: MaterialApp(
      title: 'lean_redux tasks',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0175C2)),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        // Each route shows its errors in a dialog, from UserExceptionDialog.
        builder: (context) => UserExceptionDialog<AppState>(
          child: switch (settings.name) {
            TodoDetailPage.route => TodoDetailPage(
              id: settings.arguments! as int,
            ),
            _ => const TodoListPage(),
          },
        ),
      ),
    ),
  );
}
