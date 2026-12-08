# Views

## The four parts

Every piece of UI that shows state has:

- **Connector**: a `StatelessWidget` that returns a `StoreConnector<AppState, _Vm>`. It
  passes the view model's fields to the dumb widget, one by one.
- **Factory**: `class _Factory extends VmFactory<AppState, TheConnector, _Vm>`. Its
  `fromStore()` reads `state`, and calls `isWaiting`, `isFailed`, `exceptionFor` and
  `dispatch`. All the logic that turns state into what the screen shows goes here.
- **View model**: `class _Vm extends Vm`, with final fields and
  `super(equals: [...])`.
- **Dumb widget**: takes the values and callbacks as constructor parameters. No store,
  no `context` lookups for state. It can be a `StatefulWidget` for local UI state
  (controllers, animations).

Keep the factory and view model private to the connector's file. One connector per
independent part of a screen, so a change rebuilds only that part. A page widget that
only lays out connectors needs no connector of its own.

## When the factory needs the connector

```dart
vm: () => _Factory(this),
...
class _Factory extends VmFactory<AppState, TodoDetailConnector, _Vm> {
  _Factory(super.connector);

  @override
  _Vm fromStore() {
    final todo = state.todoById(connector.id);
    ...
  }
}
```

## equals

- List every value the widget shows. Leave callbacks out.
- `equals` compares with `==`. A `List` built in `fromStore` is new every time, so it
  never compares equal. Put the state fields it is made from in `equals`, and keep the
  built list as a plain field.
- State lists compare by identity, which works because actions replace them.

## Loading and errors

```dart
isSaving: isWaiting(AddTodoAction),
isBusy: isWaiting([RenameTodoAction, DeleteTodoAction]),
error: exceptionFor(LoadTodosAction)?.message,
```

Show a spinner from `isWaiting` only when there is nothing on screen yet; otherwise keep
the data and show a small indicator.

## Callbacks that wait

`RefreshIndicator.onRefresh` needs a `Future`:

```dart
onRefresh: () => dispatchAndWait(LoadTodosAction()),
```

## Events

A text field keeps its text in a `TextEditingController`, outside the state. To clear it
from an action, put an `Event<bool>` in the state:

```dart
// State: final Event<bool> clearNewTodo;  default: Event<bool>.spent()
// Action: return state.copy(..., clearNewTodo: Event<bool>(true));
// View model: clearText: state.clearNewTodo, and list it in equals.
// Dumb widget (State class):
@override
void didUpdateWidget(NewTodoWidget oldWidget) {
  super.didUpdateWidget(oldWidget);
  if (widget.clearText.consume() ?? false) _controller.clear();
}
```

An event can be consumed once, by one widget. An event that was not consumed never
compares equal, so the view model rebuilds.

## Dialogs

Wrap the page in `UserExceptionDialog<AppState>(child: ...)`, below `MaterialApp`.
It shows each `UserException` that has the dialog on. Pass
`onShowUserExceptionDialog` to show your own dialog.
