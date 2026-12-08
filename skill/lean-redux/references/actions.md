# Actions

## Lifecycle

`dispatch(action)` runs, in order:

1. `abortDispatch()`. Return `true` to skip the action entirely: nothing else runs.
2. `before()`. May be async. If it throws, `reduce` does not run.
3. `reduce()`. Returns the new state, or `null` for no change. The store applies it.
4. `after()`. Always runs, even when `before` or `reduce` failed. Use it for cleanup.

If anything throws, `wrapError(error, stackTrace)` runs first, then the store's
`GlobalWrapError`. Each can return another error, the same one, or `null` to swallow it.

Inside an action you have `state` (current), `initialState` (when the action started),
`env`, `dispatch`, `dispatchAndWait`, `dispatchSync`, `isWaiting`, `isFailed`,
`exceptionFor` and `status`.

In an async `reduce`, read `state` again after each `await`: other actions may have
changed it meanwhile. Build the new state from `state` at the end, not from a copy taken
before the `await`.

## Dispatching

- `dispatch(action)` starts the action and returns at once.
- `dispatchAndWait(action)` returns a `Future<ActionStatus>` that completes when the
  action ends. Check `status.isCompletedOk`, `isCompletedFailed`, `isDispatchAborted`,
  `originalError` and `wrappedError`.
- `dispatchSync(action)` is for sync actions only, and throws for an async one.
- `dispatchAll` and `dispatchAndWaitAll` take a list.

An action can dispatch other actions. To change the state from inside an async action
before it ends, dispatch a small sync action for it.

## Mixins

| Mixin | Use it for | Notes |
|---|---|---|
| `Debounce` | Search fields | Runs only after dispatches stop for `debounce` ms (default 333). Earlier dispatches end with no change. |
| `Throttle` | Pull to refresh, reloads | Runs at most once per `throttle` ms (default 1000). Set `removeLockOnError` to `true` so a failed run can be retried at once. Locks are per store. |
| `NonReentrant` | Save buttons | Skips a dispatch while the same action type is running. |
| `Retry` | Flaky network calls | Retries `reduce` with exponential backoff, `maxRetries` times (default 3). Does not retry `before`. |
| `UnlimitedRetries` | With `Retry` | Retries forever. |
| `OptimisticUpdate` | Toggles, likes | Applies the new value, then saves. If saving fails, it rolls back and the error is swallowed. Implement `newValue`, `getValueFromState`, `applyState`, `saveValue`, and optionally `reloadValue`. |
| `CheckInternet` | Calls that need the network | Fails in `before` with a `ConnectionException` when offline. |
| `NoDialog` | With `CheckInternet` | The "no internet" error opens no dialog. |
| `AbortWhenNoInternet` | Background syncs | Skips the action silently when offline. |
| `UnlimitedRetryCheckInternet` | Must-succeed calls | Retries until online and successful. Do not combine with `Retry`, `NonReentrant` or the other internet mixins. |

Combining: `Throttle` and `NonReentrant` both override `abortDispatch`, so do not use
them together. `Throttle` + `CheckInternet` + `NoDialog` + `Retry` work together, because
each overrides a different step.

`OptimisticUpdate` compares the state's value with `==`. Keep the state's collection
untouched (no defensive copy in the constructor), or the rollback never matches.

When the user taps something that must not run twice (a submit button), use
`NonReentrant`. When a value must stay fresh but not be refetched too often, use
`Throttle`.

## Errors

- `UserException(message, reason: ...)` for errors the user can understand. The dialog
  shows `message`, and `reason` below it.
- `.noDialog` on a `UserException` turns the dialog off. Show it from the view model
  with `exceptionFor(SomeAction)?.message`.
- `exceptionFor` and `isFailed` clear when the same action type is dispatched again,
  or with `clearExceptionFor`.
- Throw validation errors from `before`, so `reduce` never starts.
- A `wrapError` that names the item helps: `Could not delete "Buy milk".`

## Navigation

`NavigateAction.pushNamed(route, arguments: ...)`, `NavigateAction.pop()`, `push`,
`pushReplacementNamed` and the rest mirror `Navigator`. Call
`NavigateAction.setNavigatorKey(navigatorKey)` once at startup, and pass the same key to
`MaterialApp.navigatorKey`. To navigate only after an action worked:

```dart
onDelete: () async {
  final status = await dispatchAndWait(DeleteTodoAction(id));
  if (status.isCompletedOk) dispatch(NavigateAction.pop());
},
```
