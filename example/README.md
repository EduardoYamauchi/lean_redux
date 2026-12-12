# lean_redux examples

Three apps, from small to whole. Each one has tests in [`test`](test).

## Counter

The Quick start code as an app. Each tap counts with a sync action, then loads a fact
about the number with an async one. The fake server fails the first time it sees a
multiple of 5, so you can see the error and the retry. All of it is in one file,
[`lib/counter/main.dart`](lib/counter/main.dart).

```bash
cd example
flutter run -t lib/counter/main.dart
```

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_counter.gif" width="45%"
       alt="Each tap on the plus button shows a spinner and then a fact about the number. At 5 the server fails, the error shows with a Retry button, and Retry loads the fact.">
</p>

## Sign-up form

Every keystroke is a sync action. The error under each field comes from the state, so
it can't disagree with what's typed. `SignUpAction` stops in `before` when a field is
wrong, and shows the server's answer with `isWaiting` and `exceptionFor`. The fake
server refuses `taken@example.com`. See [`lib/sign_up`](lib/sign_up).

```bash
cd example
flutter run -t lib/sign_up/main.dart
```

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_sign_up.gif" width="45%"
       alt="Tapping Sign up on an empty form shows an error under each field. Filling the fields clears them, the server refuses a taken email, and a new email signs up.">
</p>

## Tasks

A task list that uses the main parts of lean_redux. Run it in debug mode and open the
**lean_redux** tab in Flutter DevTools to watch each action and the state after it.

```bash
cd example
flutter run
```

The flask icon in the app bar breaks things on purpose: **No internet** and **Server
fails**. Turn them on to see the loading, retry and error paths.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_tasks.gif" width="45%"
       alt="Adding a task, checking one off, filtering by Active and Done, searching, and opening a task to mark it done.">
  &nbsp;
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_errors.gif" width="45%"
       alt="With Server fails on: the refresh retries and then shows an error banner, a check mark goes back, a failed delete opens a dialog, and Retry brings the list back.">
</p>

### Where to look in the task list

| Feature | File |
|---|---|
| Immutable state, `copy`, JSON | [`state/app_state.dart`](lib/state/app_state.dart), [`state/todo.dart`](lib/state/todo.dart) |
| Store setup: `environment`, `persistor`, `globalWrapError` | [`app.dart`](lib/app.dart), [`main.dart`](lib/main.dart) |
| A base action with typed services | [`actions/app_action.dart`](lib/actions/app_action.dart) |
| Sync actions | `SetFilterAction`, `SetOfflineAction` in [`actions/view_actions.dart`](lib/actions/view_actions.dart) |
| Async actions | `LoadTodosAction`, `AddTodoAction` in [`actions/todo_actions.dart`](lib/actions/todo_actions.dart) |
| `before` validation, `wrapError` | `AddTodoAction`, `DeleteTodoAction` |
| `Throttle`, `CheckInternet`, `NoDialog`, `Retry` | `LoadTodosAction` |
| `NonReentrant` | `AddTodoAction` |
| `OptimisticUpdate` | `ToggleTodoAction` |
| `Debounce` | `SearchAction` |
| Connector, factory, view model, dumb widget | every file in [`screens`](lib/screens) |
| `isWaiting`, `exceptionFor` | [`todo_list.dart`](lib/screens/todo_list/todo_list.dart), [`new_todo.dart`](lib/screens/todo_list/new_todo.dart) |
| Derived data in the view model | `_visible` in [`todo_list.dart`](lib/screens/todo_list/todo_list.dart) |
| `Event` to clear a text field | [`new_todo.dart`](lib/screens/todo_list/new_todo.dart) |
| `NavigateAction`, `dispatchAndWait` | [`todo_detail.dart`](lib/screens/todo_detail/todo_detail.dart) |
| `UserExceptionDialog` | [`app.dart`](lib/app.dart) |
| `Persistor` with `LocalJsonPersist` | [`services/app_persistor.dart`](lib/services/app_persistor.dart) |
| Action tests | [`test/actions_test.dart`](test/actions_test.dart) |
| Widget tests, `MockStore` from `package:lean_redux/testing.dart` | [`test/widgets_test.dart`](test/widgets_test.dart) |

The server in [`services/todo_api.dart`](lib/services/todo_api.dart) is fake: it keeps the
tasks in memory and answers after 400 ms. On the web, the app keeps its state in memory
too, so a reload starts over.
