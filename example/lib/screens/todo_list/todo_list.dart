import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import '../../actions/todo_actions.dart';
import '../../state/app_state.dart';
import '../../state/todo.dart';
import '../todo_detail/todo_detail.dart';

/// Connects [TodoListWidget] to the store.
class TodoListConnector extends StatelessWidget {
  const TodoListConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => TodoListWidget(
      todos: vm.visible,
      isLoading: vm.isLoading,
      error: vm.error,
      emptyText: vm.emptyText,
      onToggle: vm.onToggle,
      onOpen: vm.onOpen,
      onRefresh: vm.onRefresh,
    ),
  );
}

class _Factory extends VmFactory<AppState, TodoListConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    todos: state.todos,
    filter: state.filter,
    search: state.search,
    visible: _visible(),
    // Loading shows only while there is nothing on screen yet. A refresh
    // shows the pull-to-refresh spinner instead.
    isLoading: isWaiting(LoadTodosAction) && state.todos.isEmpty,
    error: exceptionFor(LoadTodosAction)?.message,
    emptyText: state.search.isNotEmpty
        ? 'No task matches "${state.search}".'
        : switch (state.filter) {
            Filter.all => 'No tasks yet. Add one above.',
            Filter.active => 'Nothing left to do.',
            Filter.done => 'Nothing done yet.',
          },
    onToggle: (id) => dispatch(ToggleTodoAction(id)),
    onOpen: (id) =>
        dispatch(NavigateAction.pushNamed(TodoDetailPage.route, arguments: id)),
    // RefreshIndicator waits for this Future, so its spinner stays until the
    // load ends.
    onRefresh: () => dispatchAndWait(LoadTodosAction()),
  );

  /// The tasks to show. Derived data like this belongs in the view model, not
  /// in the state.
  List<Todo> _visible() {
    final search = state.search.toLowerCase();
    return [
      for (final todo in state.todos)
        if (switch (state.filter) {
              Filter.all => true,
              Filter.active => !todo.done,
              Filter.done => todo.done,
            } &&
            todo.title.toLowerCase().contains(search))
          todo,
    ];
  }
}

class _Vm extends Vm {
  _Vm({
    required List<Todo> todos,
    required Filter filter,
    required String search,
    required this.visible,
    required this.isLoading,
    required this.error,
    required this.emptyText,
    required this.onToggle,
    required this.onOpen,
    required this.onRefresh,
  }) : super(
         // [visible] is a new list every time, so the view model compares
         // what it is made from instead.
         equals: [todos, filter, search, isLoading, error],
       );

  final List<Todo> visible;
  final bool isLoading;
  final String? error;
  final String emptyText;
  final ValueChanged<int> onToggle;
  final ValueChanged<int> onOpen;
  final Future<void> Function() onRefresh;
}

/// The list of tasks, with its loading, error and empty states.
class TodoListWidget extends StatelessWidget {
  const TodoListWidget({
    super.key,
    required this.todos,
    required this.isLoading,
    required this.error,
    required this.emptyText,
    required this.onToggle,
    required this.onOpen,
    required this.onRefresh,
  });

  final List<Todo> todos;
  final bool isLoading;
  final String? error;
  final String emptyText;
  final ValueChanged<int> onToggle;
  final ValueChanged<int> onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Center(child: CircularProgressIndicator());

    final error = this.error;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        // Lets pull to refresh work when the list is short or empty.
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (error != null) _ErrorBanner(message: error, onRetry: onRefresh),
          if (todos.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(emptyText, textAlign: TextAlign.center),
            ),
          for (final todo in todos)
            CheckboxListTile(
              key: ValueKey(todo.id),
              value: todo.done,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                todo.title,
                style: todo.done
                    ? const TextStyle(decoration: TextDecoration.lineThrough)
                    : null,
              ),
              secondary: IconButton(
                tooltip: 'Open',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => onOpen(todo.id),
              ),
              onChanged: (_) => onToggle(todo.id),
            ),
        ],
      ),
    );
  }
}

/// Connects [RefreshButtonWidget] to the store. With a mouse there is no pull
/// to refresh, so the app bar has this button too.
class RefreshButtonConnector extends StatelessWidget {
  const RefreshButtonConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _RefreshVm>(
    vm: _RefreshFactory.new,
    builder: (context, vm) =>
        RefreshButtonWidget(isLoading: vm.isLoading, onRefresh: vm.onRefresh),
  );
}

class _RefreshFactory
    extends VmFactory<AppState, RefreshButtonConnector, _RefreshVm> {
  @override
  _RefreshVm fromStore() => _RefreshVm(
    isLoading: isWaiting(LoadTodosAction),
    // Tapping again and again loads at most once every 2 seconds: Throttle
    // skips the rest.
    onRefresh: () => dispatch(LoadTodosAction()),
  );
}

class _RefreshVm extends Vm {
  _RefreshVm({required this.isLoading, required this.onRefresh})
    : super(equals: [isLoading]);

  final bool isLoading;
  final VoidCallback onRefresh;
}

/// A refresh button that turns into a spinner while loading.
class RefreshButtonWidget extends StatelessWidget {
  const RefreshButtonWidget({
    super.key,
    required this.isLoading,
    required this.onRefresh,
  });

  final bool isLoading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Refresh',
    onPressed: isLoading ? null : onRefresh,
    icon: isLoading
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.refresh),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => MaterialBanner(
    content: Text(message),
    leading: const Icon(Icons.cloud_off),
    actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
  );
}
