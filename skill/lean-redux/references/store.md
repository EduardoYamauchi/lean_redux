# Store setup

```dart
Store<AppState> createStore({
  required AppState initialState,
  required TodoApi api,
  Persistor<AppState>? persistor,
  InternetChecker? internetChecker,
}) => Store<AppState>(
      initialState: initialState,
      environment: Services(api: api), // Read in actions as `env`.
      persistor: persistor,
      globalWrapError: AppWrapError(),
      internetChecker: internetChecker,
    );
```

Put a `StoreProvider<AppState>(store: store, child: MaterialApp(...))` at the top of the
app. Create the store once, in `main`, not in a `build` method.

## Environment

`environment` takes any object. Read it through a base action with a typed getter, so
actions say `api.load()`, not `(env as Services).api.load()`. Tests pass fakes here.

## GlobalWrapError

```dart
class AppWrapError extends GlobalWrapError<AppState> {
  @override
  Object? wrap(Object error, StackTrace stackTrace, ReduxAction<AppState> action) =>
      error is ApiException ? UserException(error.message) : error;
}
```

It runs after the action's own `wrapError`.

## Persistence

Extend `Persistor<AppState>`: `readState`, `persistDifference` and `deleteState`. The
store calls `persistDifference` after the state changes, at most once every 2 seconds
(override `throttle` to change it). Read the saved state in `main` before creating the
store:

```dart
final persistor = AppPersistor();
final store = createStore(
  initialState: await persistor.readState() ?? AppState(),
  persistor: persistor,
  ...
);
```

Skip saving when only fields that should not persist changed (search text, flags).

`LocalJsonPersist` (import `package:lean_redux/local_json_persist.dart`) saves JSON with
`dart:io`. lean_redux does not depend on `path_provider`: call
`LocalPersist.setBaseDirectory(directory)` once at startup (import
`package:lean_redux/local_persist.dart`). `dart:io` does not exist on the web, so use a
conditional export (`if (dart.library.io)`) to swap the file code for another one there.

## Internet

The internet mixins ask `store.internetChecker`, which by default checks the device's
network interfaces (`navigator.onLine` on the web). Pass your own to the constructor.
`store.forceInternetOnOffSimulation` returns `true` or `false` to force a result, or
`null` to ask the checker.

## DevTools and the inspector

In debug mode the **lean_redux** tab in Flutter DevTools lists every action with its
duration and error, and shows the state after each one with the changed fields
highlighted. It reads any state class through the VM service: no `toString` needed.

The Flutter inspector shows the state on `StoreProvider` and each view model on its
`StoreConnector`. Give the state a useful `toString`, or mix in `Diagnosticable`, to
read it there.
