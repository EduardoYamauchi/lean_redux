# lean_redux example: tasks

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

## Where to look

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
| Widget tests, `MockStore` | [`test/widgets_test.dart`](test/widgets_test.dart) |

The server in [`services/todo_api.dart`](lib/services/todo_api.dart) is fake: it keeps the
tasks in memory and answers after 400 ms. On the web, the app keeps its state in memory
too, so a reload starts over.
