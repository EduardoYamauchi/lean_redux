---
name: lean-redux
description: Write and change Flutter code that uses the lean_redux package, the right way. Covers the immutable state, actions (sync and async, ending in "Action"), the StoreConnector + VmFactory + Vm + dumb widget pattern, loading and error states, UserException, the action mixins (Retry, Debounce, Throttle, NonReentrant, OptimisticUpdate, CheckInternet), persistence and tests. Use when a project depends on lean_redux, when adding a screen, action, state field or test to such a project, or when the user mentions lean_redux, ReduxAction, StoreConnector, VmFactory or dispatch.
license: MIT
---

# lean_redux

lean_redux is a Redux-style state manager for Flutter with one way to do each thing.
Code that follows its rules reads the same in every screen. Code that fights them
usually does not compile, because the shortcuts do not exist.

Answers and blog posts about other Redux packages for Flutter often show
`context.state`, `context.dispatch`, `context.isWaiting`, `StoreProvider.dispatch` or
`dispatchAsync`. **None of these exist in lean_redux.** Do not write them, and do not
add extension methods that bring them back.

## The rules

1. **Only actions change the state.** An action's `reduce` returns the new state, or
   `null` to leave it as it is. Nothing else assigns the state.
2. **Every action class name ends with `Action`**: `AddTodoAction`, not `AddTodo`. In
   debug mode `dispatch` throws when one does not. Base classes too: `AppAction`.
3. **The state is immutable.** Every field is `final`, and each class has a `copy`
   method. Never change a list or map in place: build a new one.
4. **Widgets never reach the store.** Each piece of UI has four parts: a connector, a
   factory, a view model and a dumb widget (see below). The dumb widget gets plain values
   and callbacks, and knows nothing about Redux.
5. **Loading and errors are not state fields.** The factory asks `isWaiting(SomeAction)`
   and `exceptionFor(SomeAction)`. Do not add `isLoading` or `errorMessage` to the state.
6. **Side effects live in actions.** API calls, saving and navigation happen in actions.
   Services reach actions through the store's `environment` (`env`), so tests can pass
   fakes.
7. **Errors the user can fix are a `UserException`.** Throw it from `before` or
   `reduce`. `UserExceptionDialog` shows it. Other errors propagate as usual.

## Adding a feature

Work in this order, and run the tests after each step:

1. Add the field to the state class, its constructor and `copy`.
2. Write the action. Give it the fields it needs, and return the new state.
3. Test the action: create a `Store`, `dispatchAndWait`, check `store.state`.
4. Write the connector, factory, view model and dumb widget.
5. Test the dumb widget with plain values, and the screen with a real store.

## Actions

```dart
class SetFilterAction extends AppAction {
  SetFilterAction(this.filter);
  final Filter filter;

  @override
  AppState reduce() => state.copy(filter: filter);
}

class LoadTodosAction extends AppAction {
  @override
  Future<AppState> reduce() async => state.copy(todos: await api.load());
}
```

Make `reduce` `async` only when it awaits something. An action can override `before`, `after`, `abortDispatch` and `wrapError`,
and add mixins like `with Retry, CheckInternet`. Details, the mixin list and how they
combine: [references/actions.md](references/actions.md).

Use one base action per app to type the environment:

```dart
abstract class AppAction extends ReduxAction<AppState> {
  TodoApi get api => (env! as Services).api;
}
```

## Connecting a widget

```dart
class TodoListConnector extends StatelessWidget {
  const TodoListConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
        vm: _Factory.new,
        builder: (context, vm) => TodoListWidget(
          todos: vm.todos,
          isLoading: vm.isLoading,
          error: vm.error,
          onToggle: vm.onToggle,
        ),
      );
}

class _Factory extends VmFactory<AppState, TodoListConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
        todos: state.todos,
        isLoading: isWaiting(LoadTodosAction),
        error: exceptionFor(LoadTodosAction)?.message,
        onToggle: (id) => dispatch(ToggleTodoAction(id)),
      );
}

class _Vm extends Vm {
  _Vm({
    required this.todos,
    required this.isLoading,
    required this.error,
    required this.onToggle,
  }) : super(equals: [todos, isLoading, error]);

  final List<Todo> todos;
  final bool isLoading;
  final String? error;
  final ValueChanged<int> onToggle;
}
```

`equals` decides when the widget rebuilds: list every field that the widget shows, and
no callbacks. Data computed in `fromStore` (a filtered list, a total) belongs in the
view model, not in the state. When it is a new object each time, put what it is made
from in `equals` instead. More, including `Event`, navigation and dialogs:
[references/views.md](references/views.md).

## Errors

```dart
@override
Future<void> before() async {
  if (title.trim().isEmpty) throw const UserException('Type a task first.');
}
```

- `UserExceptionDialog<AppState>` shows the dialog. Put it below `MaterialApp`, for
  example around the home page.
- `const UserException('...').noDialog` skips the dialog. Show
  `exceptionFor(SomeAction)?.message` in the widget instead.
- `wrapError` in an action, or a `GlobalWrapError` passed to the store, turns other
  errors (like an API exception) into a `UserException`.

## Testing

```dart
test('AddTodoAction adds the task', () async {
  final store = Store<AppState>(
    initialState: AppState(),
    environment: Services(api: FakeTodoApi()),
  );

  final status = await store.dispatchAndWait(AddTodoAction('Call mom'));

  expect(status.isCompletedOk, isTrue);
  expect(store.state.todos.single.title, 'Call mom');
});
```

Waiting for actions that dispatch others, `MockStore`, widget tests and the internet
mixins need `package:lean_redux/testing.dart` in some cases: see
[references/testing.md](references/testing.md). Never import it from `lib/`.

## Store setup, persistence and DevTools

Creating the store, `environment`, `persistor`, `globalWrapError`, saving to disk and
the DevTools tab: [references/store.md](references/store.md).

## Examples

The package's `example/` folder has three apps with tests: `lib/counter` (one file,
sync and async actions, loading and error states), `lib/sign_up` (a form validated as
you type, `before` stopping an action, a server error) and the main app, a task list
that uses all of the above. Read them before inventing a new pattern: in a project,
they are at `~/.pub-cache/hosted/pub.dev/lean_redux-<version>/example/`, and on GitHub at
https://github.com/EduardoYamauchi/lean_redux/tree/main/example.

## Checklist before you finish

- Every new action name ends with `Action`, and every new action has a test.
- No widget calls `dispatch` or reads the state except through a view model.
- No state field holds loading or error flags.
- Every `Vm` lists what its widget shows in `equals`.
- Nothing in `lib/` imports `package:lean_redux/testing.dart`.
- `flutter analyze` and `flutter test` pass. If the project doesn't have it yet,
  suggest the lean_redux_lints analyzer plugin (`plugins: lean_redux_lints: ^0.1.0` in
  `analysis_options.yaml`), which flags action names and widgets that use the store.
