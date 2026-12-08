import 'package:lean_redux/lean_redux.dart';

import '../services/todo_api.dart';
import '../state/app_state.dart';
import '../state/todo.dart';
import 'app_action.dart';

/// Loads the tasks from the server.
///
/// - [Throttle]: pull to refresh runs it at most once every 2 seconds. A failed
///   load drops the lock, so the user can retry right away.
/// - [CheckInternet] with [NoDialog]: offline, it fails at once with a "no
///   internet" error, shown in the list instead of a dialog.
/// - [Retry]: when the server fails, it tries again up to 3 times, waiting
///   longer each time.
class LoadTodosAction extends AppAction
    with Throttle, CheckInternet, NoDialog, Retry {
  @override
  int get throttle => 2000;

  @override
  bool get removeLockOnError => true;

  @override
  Future<AppState> reduce() async => state.copy(todos: await api.load());

  /// The list shows this error itself, so it opens no dialog.
  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      error is ApiException
      ? const UserException('Could not load your tasks.').noDialog
      : error;
}

/// Adds a task. The server gives it its id.
///
/// [NonReentrant] ignores a second tap while the first one is still saving.
class AddTodoAction extends AppAction with NonReentrant, CheckInternet {
  AddTodoAction(this.title);

  final String title;

  /// Runs before `reduce`. A [UserException] thrown here stops the action and
  /// shows a dialog. Then [CheckInternet] checks the connection.
  @override
  Future<void> before() async {
    if (title.trim().isEmpty) throw const UserException('Type a task first.');
    await super.before();
  }

  @override
  Future<AppState> reduce() async {
    final todo = await api.add(title.trim());
    return state.copy(
      todos: [...state.todos, todo],
      clearNewTodo: Event<bool>(true),
    );
  }
}

/// Checks or unchecks a task.
///
/// [OptimisticUpdate] flips the check mark at once, then saves. If saving
/// fails, it puts the check mark back.
class ToggleTodoAction extends AppAction with OptimisticUpdate {
  ToggleTodoAction(this.id);

  final int id;

  @override
  Object? newValue() => [
    for (final todo in state.todos)
      if (todo.id == id) todo.copy(done: !todo.done) else todo,
  ];

  @override
  Object? getValueFromState(AppState state) => state.todos;

  @override
  AppState applyState(Object? value, AppState state) =>
      state.copy(todos: value! as List<Todo>);

  @override
  Future<void> saveValue(Object? newValue) =>
      api.update((newValue! as List<Todo>).firstWhere((todo) => todo.id == id));
}

/// Renames a task.
class RenameTodoAction extends AppAction with CheckInternet {
  RenameTodoAction(this.id, this.title);

  final int id;
  final String title;

  @override
  Future<AppState?> reduce() async {
    final todo = state.todoById(id);
    if (todo == null) return null; // Deleted meanwhile: nothing to change.
    if (title.trim().isEmpty) throw const UserException('A task needs a name.');

    final renamed = todo.copy(title: title.trim());
    await api.update(renamed);
    return state.copy(
      todos: [for (final t in state.todos) t.id == id ? renamed : t],
    );
  }
}

/// Deletes a task.
class DeleteTodoAction extends AppAction with CheckInternet {
  DeleteTodoAction(this.id);

  final int id;

  @override
  Future<AppState> reduce() async {
    await api.delete(id);
    return state.copy(todos: state.todos.where((t) => t.id != id).toList());
  }

  /// Names the task in the message, and keeps the server's reason with it.
  @override
  Object? wrapError(Object error, StackTrace stackTrace) {
    if (error is! ApiException) return error;
    final title = state.todoById(id)?.title ?? 'the task';
    return UserException('Could not delete "$title".', reason: error.message);
  }
}
