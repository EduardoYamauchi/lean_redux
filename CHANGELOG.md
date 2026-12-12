## 3.0.0

A smaller API. The test tools move to their own library, and code left from the fork
is gone.

* `package:lean_redux/testing.dart` is new. Import it in tests, next to
  `package:lean_redux/lean_redux.dart`. It has `MockStore`, `StoreTester`,
  `ConnectorTester`, `TestInfo`, `UpdateStateAction`, and a `StoreTesting` extension on
  `Store` with the methods below. The main library no longer exports any of them.
* `Store`, `ReduxAction` and `VmFactory` keep `dispatch` and `dispatchAndWait`. The
  other ways to dispatch and the wait methods are now test tools.
* The six wait methods became two. `waitCondition` waits for the state, as before.
  `waitActions` waits until actions stop being in progress: given objects, given
  types, or all of them. It completes with the action whose end met the condition.
* `OptimisticUpdate` changes the state with a private action of its own, so DevTools
  and your observers no longer see an `UpdateStateAction` there.
* Removed: `CloudSync` and the `cloudSync` parameter of `Store`, with its seven
  methods. The class was empty and nothing implemented it.
* Removed: the `cache1state`, `cache2states` and other `cache*` functions, and the
  vendored weak_map code behind them. They were not documented and the examples didn't
  use them.
* The dartdoc lost its empty `//` lines and examples written in other languages. The
  examples of the new library and of `OptimisticUpdate` now run as tests.

How to update:

| 2.x | 3.0.0 |
|---|---|
| `MockStore`, `MockAction`, `StoreTester`, `ConnectorTester`, `TestInfo`, `UpdateStateAction` | The same, from `package:lean_redux/testing.dart` |
| `store.dispatchSync`, `store.dispatchAll`, `store.dispatchAndWaitAll`, `store.dispatchAndWaitAllActions` | The same, from `package:lean_redux/testing.dart` |
| `store.waitCondition(...)` | The same, from `package:lean_redux/testing.dart` |
| `store.waitAllActions([])` | `store.waitActions()` |
| `store.waitAllActions([a, b])` | `store.waitActions(actions: [a, b])` |
| `store.waitActionType(MyAction)` | `store.waitActions(types: [MyAction])` |
| `store.waitAllActionTypes([A, B])` | `store.waitActions(types: [A, B])` |
| `store.waitAnyActionTypeFinishes([A])` | `store.waitActions(types: [A])` once the action is running, or `waitCondition` on the state it changes |
| `store.waitActionCondition(...)` | `waitActions` or `waitCondition` |
| `store.getConnectorTester(...)`, `store.onReduce`, `store.initTestInfoPrinter(...)` | The same, from `package:lean_redux/testing.dart` |
| `dispatchSync`, `dispatchAll`, `dispatchAndWaitAll`, `waitCondition`, `waitAllActions` inside an action or a `VmFactory` | `dispatch` or `dispatchAndWait`. In tests, call the store |
| `Store(cloudSync: ...)` and its methods | A `Persistor`, or your own action that syncs |
| `cache1state` and the other `cache*` functions | Compute the value in the view model factory, or memoize it in your state class |

## 3.0.0-dev.1

Prerelease of 3.0.0, with the same changes.

## 2.3.0

`UpdateStateAction` dispatches about 3x faster in release builds.

* Reading the `runtimeType` of a generic class like `UpdateStateAction<AppState>`
  costs about 170 ns in AOT code, and dispatch did it every time. The action now works
  out what it needs when it's created. On the Mac where it was measured, a dispatch went
  from about 248 ns to 78 ns. Your own non-generic actions don't change. The README's
  Speed section says what a generic action class of your own costs.

An analyzer plugin, [lean_redux_lints](https://pub.dev/packages/lean_redux_lints), published as its own package.

* `action_name_suffix` warns when an action class name doesn't end in `Action`, while
  you type, before the debug assert fires.
* `avoid_store_in_widgets` warns when a widget or its `State` reads the store or
  dispatches through it instead of using a view model.
* Apps enable it in `analysis_options.yaml`, so it never becomes a dependency. It needs
  Dart 3.10 or newer.

Two more examples, and snippets for VS Code.

* `example/lib/counter` is the Quick start code as an app, with loading and error
  states. `example/lib/sign_up` is a form validated as you type, with a server that
  can refuse it. Both have tests, and the README shows them in GIFs.
* `snippets/lean_redux.code-snippets` writes a state, an action, a connector, a factory
  and a view model. A test expands each snippet and the analyzer checks the result.

Questions now go to GitHub Discussions. The publish workflow uses setup-dart 1.8.2.

## 2.3.0-dev.1

Prerelease of 2.3.0, with the same changes.

## 2.2.3

No changes to the code. The persistence, throttle and action order tests no longer
depend on how late a timer fires, so CI stays green on slow runners.

## 2.2.2

No changes to the code. lean_redux has a website, https://yamauchi.dev/lean_redux. The
README links to it and the package page on pub.dev shows it as the homepage. The
throttle tests no longer depend on how fast the machine runs them.

## 2.2.1

No changes to the code. The README shows the example app and the DevTools tab in GIFs,
and the debounce tests no longer depend on how fast the machine runs them.

## 2.2.0

A lean_redux tab in Flutter DevTools.

* It lists every dispatched action with its duration and error, and shows the state
  after each one with the changed fields highlighted. It reads the fields of any state
  class through the VM service, so it needs no `toString`, `Diagnosticable` or `toJson`.
* The store talks to it through `dart:developer` only, and stays silent until the tab
  connects. Release builds leave it out.
* The package archive grows to about 7 MB, because it carries the compiled extension.

A new example app, and a skill for coding agents.

* `example` is now one complete app, a task list, in place of the 18 small examples
  that came from async_redux. It uses async actions, `isWaiting` and `exceptionFor`,
  `UserException`, `wrapError` and `GlobalWrapError`, the `Retry`, `Throttle`,
  `Debounce`, `NonReentrant`, `OptimisticUpdate` and `CheckInternet` mixins, `Event`,
  `NavigateAction`, a `Persistor` and the store's environment, with 25 tests. CI runs
  them.
* `skill/lean-redux` is an Agent Skill that teaches coding agents to write lean_redux
  code: the rules, the connector pattern, the mixins and testing. See "Using an AI
  agent" in the README.

## 2.2.0-dev.1

Prerelease of 2.2.0, with the same changes.

## 2.1.0

See the state in the Flutter inspector.

* `StoreProvider` shows the current state, the actions running, `dispatchCount`,
  `reduceCount` and `stateTimestamp` in the inspector.
* `StoreConnector` is now a `StatefulWidget` that listens to the store directly, without
  a stream pipeline or a `StreamBuilder`. Each connector is one element in the tree
  instead of three, and its state shows the view model (and a `Vm`'s `equals`) in the
  inspector. With 1000 connectors on screen, an update takes about a third less time.
  The constructor and parameters are the same. Code that treated `StoreConnector` as
  a `StatelessWidget` needs to change.
* Changing `rebuildOnChange` on an existing connector now starts or stops listening.
* The README opens with a loading and error example, tested like every other snippet.
  The labels in the flow diagram no longer overlap its boxes.

## 2.0.1

Back to 160 pub points with the latest Flutter.

* lean_redux no longer imports `package:flutter/material.dart` or
  `package:flutter/cupertino.dart`. Flutter 3.47 deprecated both in favor of the
  `material_ui` and `cupertino_ui` packages, and pub.dev took 10 points for it. Adding
  those packages would bring `intl` and others into your app, so lean_redux now uses
  only `package:flutter/widgets.dart`.
* The default `UserExceptionDialog` dialog is now built with the widgets layer. It keeps
  the same buttons, order, results and callbacks, follows the platform and dark mode,
  and no longer picks up the Material or Cupertino theme. Pass
  `onShowUserExceptionDialog` to show your own dialog.
* Vendored files are formatted like the rest of the code.
* CI runs pana with the latest stable Flutter and fails below 160 points.
* Each release archive on pub.dev gets a signed SLSA build provenance. SECURITY.md
  shows how to verify it.
* README badges for pub points, OpenSSF Scorecard and the project signals.
* Tests compile with Dart 3.14, where `NetworkInterface.addresses` changed type.

## 2.0.0

Faster dispatch. Sync actions take about half the time of 1.1.0 in a release build.
The action lifecycle and the public API are the same, but two things you can observe
changed. Most apps need no change. If your code reads `onChange` and expects one event
per action, or compares `stateTimestamp` between actions of the same burst, read the
first two items.

* `onChange` now batches. Changes in the same microtask emit one event with the latest
  state, so a burst of actions rebuilds each `StoreConnector` once. Pass
  `syncStream: true` to the `Store` to get every change right away, as before.
* `stateTimestamp` is now read once per microtask. Changes in the same burst share it.
* In a release build on an Apple M2 Max, a sync action takes 89 ns (189 ns in 1.1.0)
  and an async action 585 ns (667 ns). That is 93,000 sync actions or 14,000 async ones
  in a 120 FPS frame.
* `actionsInProgress` no longer hashes. Each action keeps its slot in a buffer that
  never shrinks, so running one action at a time does not allocate.
* No test info snapshots when nothing listens to them.
* The async path no longer allocates closures it doesn't use.
* The benchmark runs as a macOS release app with `benchmark/tool/run_aot_benchmark.sh`,
  and the README shows lean_redux numbers only.

## 1.1.0

Faster dispatch, with the same action lifecycle and the same public API.

* Sync actions update the state about 1.6 times as fast as async_redux 29.3.2, and
  async actions about 1.35 times. On the benchmark machine, 43,000 sync updates or
  9,200 async updates fit in one 120 FPS frame.
* The store works out once per action type whether `before`, `reduce` and `wrapReduce`
  are sync or async, instead of checking on every dispatch.
* Async actions chain their futures by hand instead of running in an `async` function,
  with the same order of `before`, `reduce`, `after`, error handling and observers.
* `dispatchAndWait` returns the future of an async action directly.
* No work for `waitCondition`, `isWaiting` and `isFailed` when nothing is waiting.
* Actions that finish without errors share their `ActionStatus` objects. The
  `ActionStatus` constructor is now `const`.
* The benchmark compares with async_redux, and runs its timed loop in the root zone.
* Versions 1.0.0 and 1.0.1 are retracted. Use 1.1.0.

## 1.0.1

* Docs: the README shows the state flow as a diagram, and a header image replaces the
  badges that GitHub's image proxy failed to load.
* The package passes the `lints` core rules that pub.dev checks: braces in every `if`,
  type annotations on private helpers, and backticks around generic types in doc
  comments. Public names did not change.
* Examples: links point to this repository, and the test file is
  `main_before_and_after_state_test.dart`.
* New versions are published to pub.dev by GitHub Actions when a version tag is pushed.

## 1.0.0

First version of lean_redux, based on async_redux 25.4.0 by Marcelo Glasberg.
For the history before it, see the
[async_redux changelog](https://pub.dev/packages/async_redux/changelog).

* One way to use it: state, view model, dumb widget. A `StoreConnector` builds the view
  model with a `VmFactory`, the widget gets data and callbacks, and only actions change
  the state.
* Breaking: removed the `BuildContext` extensions (`context.dispatch`, `context.state`,
  `getState`, `isWaiting`, `isFailed`, `exceptionFor`, `clearExceptionFor` and the other
  dispatch variants) and the static methods of `StoreProvider` (`state`, `dispatch` and
  its variants, `waitCondition`, `waitAllActions`, `isWaiting`, `isFailed`,
  `exceptionFor`, `clearExceptionFor`, `backdoorInheritedWidget` and
  `backdoorStaticGlobal`). `StoreProvider` only gives the store to `StoreConnector`s.
  Read the state and dispatch in a `VmFactory` instead.
* Breaking: every action class name must end with `Action`. In debug mode, `dispatch`
  fails with an `AssertionError` that names the class to rename.
* Breaking: `Store.defineState` and `StoreTester.defineState` are `@visibleForTesting`.
* Breaking: requires Dart 3.10 and Flutter 3.38.1 or newer.
* The only dependencies are `flutter` and `meta`. Removed `async_redux_core`,
  `connectivity_plus`, `fast_immutable_collections`, `file`, `logging`, `path`,
  `path_provider`, `weak_map` and `collection`. Runtime packages went from 52 to 7.
* Breaking: internet mixins use `Store.internetChecker`, and `checkConnectivity()` became
  `hasInternet()`.
* Breaking: `LocalPersist.setBaseDirectory` replaces the `path_provider` based helpers
  and `setFileSystem`.
* Breaking: `UserException` translations use `translateCode` and `defaultJoinString`.
  `setLocale` and `codeTranslations` were removed.
* Breaking: `AdvancedUserException.props` is a `Map`. `Log` takes an `output` function.
  `Store.immutableCollectionEquality` was removed.
* Breaking: removed the APIs 25.4.0 marked as deprecated: `dispatchAsync`, `wrapError` on
  the store, the `WrapError` class, `ActionStatus.isBeforeDone`, `isReduceDone`,
  `isAfterDone` and `isFinished`, and `widget` in view models.
* Breaking: `LocalPersist.maxJsonSize` is 65535, the most the 2-byte size header holds.
* Fix: `ConnectionException` message when there is no host, and its `noDialog` getter.
* Fix: `LocalPersist` and `LocalJsonPersist` no longer throw when the file disappears
  during `load`, `delete` or `length`, and an object of 65536 bytes is rejected instead
  of being written corrupted.
* Fix: the vendored `WeakMap.get` and `getOrThrow` behave as documented for missing keys.
* Fix: `exceptionFor` and `isFailed` check every item of a list, accept an action, and
  no longer throw synchronously for an invalid item.
* Fix: `WaitAction` with a `delay` changes the state after the delay. Before, it never
  did.
* Fix: `DevelopmentErrorObserver` puts errors in the queue with a typed store.
* Fix: `UserExceptionAction` keeps its `onOk` and `onCancel` callbacks.
* Fix: `Event.consumeFrom` and `Event.from` reach the second event when the first is
  spent, also for events without a type.
* Fix: `StoreConnector` with a `converter` no longer rebuilds from a state that
  `shouldUpdateModel` rejected.
* Fix: `PersistorPrinterDecorator` prints the new state.
* Docs: the order of `WrapReduce` and the action's `wrapReduce`, the default of
  `showCupertinoDialogSuper`, and `TestInfo.processedError` now match the code.
* Tests: line coverage of `lib/` is above 99%, and CI enforces it. The persistence
  tests now run on every OS and in CI. Added tests for the internet
  mixins, `OptimisticUpdate`, `Log` and the vendored `weak_map`, and ported the
  `UserException` tests from `async_redux_core`.
