import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'actions/todo_actions.dart';
import 'app.dart';
import 'services/app_persistor.dart';
import 'services/json_file.dart';
import 'services/todo_api.dart';
import 'state/app_state.dart';
import 'state/todo.dart';

/// A task list that uses the main parts of lean_redux. Start with
/// `state/app_state.dart`, then `actions/`, then `screens/`.
///
/// Run it in debug mode and open the lean_redux tab in Flutter DevTools to
/// watch every action and the state after it.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Read what the last run saved, before the first frame.
  await JsonFile.setUp();
  final persistor = AppPersistor(JsonFile('tasks'));
  final initialState = await persistor.readState() ?? AppState(todos: _samples);

  final store = createStore(
    initialState: initialState,
    // The fake server starts with the saved tasks, so they survive a restart.
    api: TodoApi(initial: initialState.todos),
    persistor: persistor,
  );

  NavigateAction.setNavigatorKey(navigatorKey);

  // Show the saved tasks at once, and refresh them from the server.
  store.dispatch(LoadTodosAction());

  runApp(TodoApp(store: store));
}

const _samples = [
  Todo(id: 1, title: 'Add a task above'),
  Todo(id: 2, title: 'Open the lean_redux tab in DevTools'),
  Todo(id: 3, title: 'Turn on "Server fails" and refresh'),
  Todo(id: 4, title: 'Read the README', done: true),
];
