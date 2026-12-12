# Testing

The test tools live in `package:lean_redux/testing.dart`. Import it in tests only,
never in `lib/`:

```dart
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';
```

It adds to the store `waitCondition`, `waitActions`, `dispatchSync`, `dispatchAll`,
`dispatchAndWaitAll` and `dispatchAndWaitAllActions`, plus `MockStore`, `StoreTester`,
`ConnectorTester` and `UpdateStateAction`.

## Actions

No widgets needed. Create a store with fakes in its environment, dispatch, check.

```dart
late FakeTodoApi api;
late Store<AppState> store;

setUp(() {
  api = FakeTodoApi(latency: Duration.zero);
  store = Store<AppState>(
    initialState: AppState(),
    environment: Services(api: api),
  );
});

test('a failed delete names the task', () async {
  api.failing = true;

  final status = await store.dispatchAndWait(DeleteTodoAction(1));

  final error = status.wrappedError! as UserException;
  expect(error.message, 'Could not delete "Buy milk".');
});
```

- `status.originalError` is what was thrown. `status.wrappedError` is what is left after
  `wrapError` and `GlobalWrapError`.
- Share one function that creates the store between `main` and the tests, so both use
  the same setup.
- `Retry` really waits (0.35 s, 0.7 s, 1.4 s by default). Give such tests a longer
  `timeout`.
- To test offline: `store.forceInternetOnOffSimulation = () => false;`.
- `Debounce`: dispatch several times without awaiting, then `dispatchAndWait` the last.
- `Throttle` locks belong to each store. A new store in `setUp` starts clean.

## Dumb widgets

Pump them with plain values and lists of recorded callbacks. No store.

```dart
final toggled = <int>[];
await tester.pumpWidget(MaterialApp(
  home: Scaffold(body: TodoListWidget(todos: [...], onToggle: toggled.add, ...)),
));
await tester.tap(find.text('Buy milk'));
expect(toggled, [1]);
```

## Screens

Pump the real app with a real store and fake services.

- Widget tests run on fake time, where the device internet check never completes. A
  store whose actions use `CheckInternet` needs
  `internetChecker: () async => true` in its constructor.
- Set `NavigateAction.setNavigatorKey(navigatorKey)` in `setUpAll` when the screens
  navigate through actions.
- `Debounce` needs time to pass: `await tester.pump(const Duration(milliseconds: 300));`.

## Actions that dispatch other actions

Wait for what they start, then check the state:

```dart
store.dispatch(StartAppAction()); // Dispatches LoadTodosAction.
await store.waitActions(types: [LoadTodosAction]);
await store.waitCondition((state) => state.todos.isNotEmpty);
```

`waitActions()` with no arguments waits until no action is in progress, and
`waitActions(actions: [a, b])` waits for those objects. It throws when nothing it waits
for is running; pass `completeImmediately: true` when that is fine.

## MockStore and StoreTester

`MockStore` replaces chosen action types. A `null` mock skips the action:

```dart
final store = MockStore<AppState>(
  initialState: AppState(todos: [milk]),
  environment: Services(api: FakeTodoApi()),
  mocks: {LoadTodosAction: null},
);
```

`StoreTester` records every dispatch and can wait for a given action type
(`wait`, `waitUntil`, `waitUntilAll`). Use it when the order of dispatches matters.
`UpdateStateAction(newState)` sets the state in a test without writing an action. Never
use it in app code.
