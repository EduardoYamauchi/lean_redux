<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/header.png" width="100%"
       alt="lean_redux. Minimal, secure and tested code. Fast, and free of dependency problems. 1 package added to your app, 99%+ line coverage enforced in CI, 100k actions per 120 FPS frame, 6 platforms, Dart 3.10+.">
</p>

<p align="center">
  <a href="https://pub.dev/packages/lean_redux"><img src="https://img.shields.io/pub/v/lean_redux?logo=dart&label=pub.dev" alt="pub.dev"></a>
  <a href="https://pub.dev/packages/lean_redux/score"><img src="https://img.shields.io/pub/points/lean_redux?logo=dart&label=pub%20points" alt="pub points"></a>
  <a href="https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml"><img src="https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml/badge.svg?branch=main" alt="build"></a>
  <a href="https://codecov.io/gh/EduardoYamauchi/lean_redux"><img src="https://codecov.io/gh/EduardoYamauchi/lean_redux/graph/badge.svg" alt="codecov"></a>
  <a href="https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux"><img src="https://api.securityscorecards.dev/projects/github.com/EduardoYamauchi/lean_redux/badge" alt="OpenSSF Scorecard"></a>
  <a href="https://github.com/EduardoYamauchi/lean_redux/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="license: MIT"></a>
</p>

<p align="center">
  <a href="#dependency-footprint"><img src="https://img.shields.io/badge/dependencies-flutter%20%2B%20meta-2ea043" alt="dependencies: flutter and meta"></a>
  <a href="#project-signals"><img src="https://img.shields.io/badge/coverage-99%25%20enforced%20in%20CI-2ea043" alt="coverage: 99% enforced in CI"></a>
  <a href="#project-signals"><img src="https://img.shields.io/badge/provenance-signed%2C%20SLSA-2ea043" alt="provenance: signed, SLSA"></a>
  <a href="#project-signals"><img src="https://img.shields.io/badge/platforms-iOS%20%7C%20Android%20%7C%20Web%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-0175c2" alt="platforms: iOS, Android, Web, macOS, Windows, Linux"></a>
  <a href="#speed"><img src="https://img.shields.io/badge/release%20build-100k%20actions%20per%20frame-0175c2" alt="release build: 100k actions per frame"></a>
</p>

<p align="center">
  <a href="https://yamauchi.dev/lean_redux">Website</a> &nbsp;·&nbsp;
  <a href="https://pub.dev/packages/lean_redux">pub.dev</a> &nbsp;·&nbsp;
  <a href="#speed">Benchmarks</a> &nbsp;·&nbsp;
  <a href="#project-signals">Project signals</a> &nbsp;·&nbsp;
  <a href="https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux">OpenSSF Scorecard</a> &nbsp;·&nbsp;
  <a href="https://github.com/EduardoYamauchi/lean_redux/blob/main/CHANGELOG.md">Changelog</a>
</p>

**Predictable state for Flutter, in one package.**

lean_redux is Redux for Flutter, with sync and async actions. Your app gets no package
from it that Flutter doesn't already bring.

- **One way to change the state.** Widgets get data and callbacks from a view model,
  and only actions change the state, sync or async. Widgets never touch the store, so
  every screen has the same shape.
- **One package.** The only dependencies are `flutter` and `meta`, and Flutter already
  brings `meta`. Fewer packages means fewer ways in for a supply-chain attack, and CI
  fails if anything else gets in.
- **Async built in.** Any action can be `async`. The store knows which actions are
  running and which failed, so your state needs no `isLoading` or `error` fields.
- **Verified.** 160 of 160 pub points, more than 99% line coverage enforced in CI, and
  signed releases you can check yourself. [Evidence](#project-signals)

Here is a screen that loads a user. It shows "Loading..." while it waits, and a retry
button when the call fails. The action:

```dart
class LoadUserAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async => state.copy(user: await api.loadUser());

  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      const UserException('Could not load the user');
}
```

The view model asks the store, and the widget only shows what it gets:

```dart
class _Factory extends VmFactory<AppState, UserConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
        user: state.user,
        isLoading: isWaiting(LoadUserAction),
        error: exceptionFor(LoadUserAction)?.message,
        onRetry: () => dispatch(LoadUserAction()),
      );
}

// In UserWidget:
@override
Widget build(BuildContext context) {
  if (isLoading) return const Text('Loading...');
  if (error != null) return Button(error!, onTap: onRetry);
  return Text(user);
}
```

There is one way data flows, and one way the state changes:

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/state_flow.png" width="100%"
       alt="State goes to the view model through a StoreConnector. The view model gives data and callbacks to a dumb widget. On a tap, the widget's callback dispatches an action. The action's reduce returns the new state.">
</p>

## Install

```bash
flutter pub add lean_redux
```

```dart
import 'package:lean_redux/lean_redux.dart';
```

Optionally, turn on the [lean_redux_lints](lean_redux_lints) analyzer plugin. It warns
about an action name that doesn't end in `Action`, and about a widget that reads the
store or dispatches through it. It goes in `analysis_options.yaml`, so it never becomes
a dependency of your app:

```yaml
plugins:
  lean_redux_lints: ^0.1.0
```

Dev versions, like `3.0.0-dev.1`, carry what the next stable version will have. An app
gets one only when its constraint asks for it.

## Quick start

### 1. Create the state and the store

The state is an immutable class. The store holds it.

```dart
@immutable
class AppState {
  const AppState({this.counter = 0, this.description = ''});

  final int counter;
  final String description;

  AppState copy({int? counter, String? description}) => AppState(
        counter: counter ?? this.counter,
        description: description ?? this.description,
      );
}

final store = Store<AppState>(initialState: const AppState());
```

### 2. Write actions

An action's `reduce` returns the new state. Make it `async` and lean_redux waits for it.
There are no reducers to register, no middleware, and no thunks.

```dart
class IncrementAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => state.copy(counter: state.counter + 1);
}

class LoadDescriptionAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    final text = await fetchDescription(state.counter); // Your own API call.
    return state.copy(description: text);
  }
}
```

Every action class name ends with `Action`. In debug mode, `dispatch` fails with a clear
message when one doesn't, so the rule holds across the whole codebase.

### 3. Connect the state to a widget

Put a `StoreProvider` above your app. Then each screen or component has three parts:

- a **connector** (`CounterConnector`) that picks the view model and the widget;
- a **factory** (`_Factory`) that builds the view model from the state, with callbacks
  that dispatch actions;
- a **dumb widget** (`CounterWidget`) that receives data and callbacks, and nothing else.

```dart
void main() => runApp(
      StoreProvider<AppState>(
        store: store,
        child: const MaterialApp(home: CounterConnector()),
      ),
    );

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
        vm: _Factory.new,
        builder: (context, vm) => CounterWidget(
          counter: vm.counter,
          description: vm.description,
          isLoading: vm.isLoading,
          error: vm.error,
          onIncrement: vm.onIncrement,
        ),
      );
}

class _Factory extends VmFactory<AppState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
        counter: state.counter,
        description: state.description,
        isLoading: isWaiting(LoadDescriptionAction),
        error: exceptionFor(LoadDescriptionAction)?.message,
        onIncrement: () {
          dispatch(IncrementAction());
          dispatch(LoadDescriptionAction());
        },
      );
}

class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.description,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
  }) : super(equals: [counter, description, isLoading, error]);

  final int counter;
  final String description;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;
}

class CounterWidget extends StatelessWidget {
  const CounterWidget({
    super.key,
    required this.counter,
    required this.description,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
  });

  final int counter;
  final String description;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Text('$counter'),
          if (isLoading)
            const CircularProgressIndicator()
          else
            Text(error ?? description),
        ]),
        floatingActionButton: FloatingActionButton(
          onPressed: onIncrement,
          child: const Icon(Icons.add),
        ),
      );
}
```

The widget rebuilds only when a field listed in `equals` changes. `isWaiting` and
`exceptionFor` give the view model loading and error states for any action, with no
extra fields in your state. `CounterWidget` knows nothing about Redux, so you can test
and reuse it with plain values.

## Examples

[`example`](example) has three apps, all with tests. The counter is the Quick start as
a whole app, with a fake server that fails now and then. The sign-up form validates
every field as you type and shows what the server answers.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_counter.gif" width="45%"
       alt="The counter example: each tap on the plus button shows a spinner and then a fact about the number. At 5 the server fails, the error shows with a Retry button, and Retry loads the fact.">
  &nbsp;
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_sign_up.gif" width="45%"
       alt="The sign-up example: tapping Sign up on an empty form shows an error under each field. Filling the fields clears them, the server refuses a taken email, and a new email signs up.">
</p>

The task list has loading and error states, retries, optimistic updates, search,
navigation and persistence. On the right, the server fails on purpose: the refresh
retries, the check mark goes back, and Retry brings the list back.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_tasks.gif" width="45%"
       alt="The example app: adding a task, checking one off, filtering by Active and Done, searching, and opening a task to mark it done.">
  &nbsp;
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_errors.gif" width="45%"
       alt="The example app with a failing server: the refresh retries and then shows an error banner, a check mark goes back, a failed delete opens a dialog, and Retry brings the list back.">
</p>

## Errors

Throw a `UserException` for errors the user can fix. The action fails, the state is not
changed, and `UserExceptionDialog` shows the message:

```dart
class SaveNameAction extends ReduxAction<AppState> {
  SaveNameAction(this.name);
  final String name;

  @override
  AppState reduce() {
    if (name.isEmpty) throw const UserException('Name is required');
    return state.copy(description: name);
  }
}

// Somewhere below MaterialApp:
UserExceptionDialog<AppState>(child: const HomePage());
```

The dialog uses only Flutter's widgets layer and follows the platform and dark mode.
Pass `onShowUserExceptionDialog` to show your own. To show the error inline instead,
throw `const UserException('Name is required').noDialog` and pass
`exceptionFor(SaveNameAction)?.message` from the view model to the widget.

Other errors are thrown as usual. Override `wrapError` in the action, or pass
`globalWrapError` to the store, to turn them into a `UserException`.

## Actions and mixins

Besides `reduce`, an action can override `before()` (if it throws, `reduce` doesn't
run), `after()` (always runs, even on failure), `abortDispatch()` and `wrapError`.
`dispatch` returns right away. `dispatchAndWait` returns a `Future` that completes when
the action finishes, with an `ActionStatus` saying whether it worked.

Add behavior with `with`:

```dart
class SearchAction extends ReduxAction<AppState> with Debounce {
  SearchAction(this.term);
  final String term;

  @override
  int get debounce => 300; // Milliseconds.

  @override
  Future<AppState> reduce() async =>
      state.copy(description: await searchApi(term));
}
```

| Mixin | What it does |
|---|---|
| `Debounce` | Runs only after dispatches stop for a while. Search fields. |
| `Throttle` | Runs at most once per period. Pull to refresh. |
| `NonReentrant` | Ignores a dispatch while the same action is still running. |
| `Retry`, `UnlimitedRetries` | Retries with exponential backoff when the action fails. |
| `OptimisticUpdate` | Changes the state first, saves after, rolls back on failure. |
| `CheckInternet`, `NoDialog` | Fails with a "no internet" error when offline. |
| `AbortWhenNoInternet` | Skips the action silently when offline. |
| `UnlimitedRetryCheckInternet` | Keeps retrying until there is internet and the action works. |

The internet mixins ask `store.internetChecker`, which uses only the Dart SDK. Plug in
your own with `store.internetChecker = () async => myBackendIsReachable();`.

## Testing

Create a store, dispatch, check the state:

```dart
test('IncrementAction', () async {
  final store = Store<AppState>(initialState: const AppState());

  await store.dispatchAndWait(IncrementAction());

  expect(store.state.counter, 1);
});

test('SaveNameAction requires a name', () async {
  final store = Store<AppState>(initialState: const AppState());

  final status = await store.dispatchAndWait(SaveNameAction(''));

  expect(status.isCompletedFailed, isTrue);
  expect(status.originalError, isA<UserException>());
});
```

The test tools live in their own library, so they never show up in app code:

```dart
import 'package:lean_redux/testing.dart';

test('the counter loads a description', () async {
  final store = Store<AppState>(initialState: const AppState());

  store.dispatch(LoadDescriptionAction());
  await store.waitActions(types: [LoadDescriptionAction]);

  expect(store.state.description, 'Zero');
});
```

It adds `waitCondition` and `waitActions` to the store, plus `MockStore`, which
replaces chosen actions with mocks, and `StoreTester`, which records every dispatch.
To simulate being offline, set `store.forceInternetOnOffSimulation = () => false`.

## Debugging

lean_redux adds a **lean_redux** tab to Flutter DevTools. Run your app in debug mode,
open DevTools, and enable the extension the first time it asks.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/devtools.gif" width="100%"
       alt="The example app next to the lean_redux DevTools tab: each tap shows up as an action, selecting AddTodoAction opens the state after it with the new task highlighted, and a failed LoadTodosAction shows its error.">
</p>

The tab lists every action as it happens, with its duration and error, and shows the
state after each one with the changed fields highlighted. Any state class works, with no
`toString` or `toJson`. Release builds leave all of it out.

The Flutter inspector shows the state too. Select the `StoreProvider` to see the state,
the actions running and the counters, or a `StoreConnector` to see its view model. To
expand the state's fields there, mix in `Diagnosticable`:

```dart
class AppState with Diagnosticable {
  const AppState({this.counter = 0});
  final int counter;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('counter', counter));
  }
}
```

## Persistence

Give the store a `Persistor` and it saves the state as it changes, at most once every
2 seconds by default:

```dart
class AppPersistor extends Persistor<AppState> {
  @override
  Future<AppState?> readState() async => null; // Read from disk, a database, etc.

  @override
  Future<void> persistDifference({
    required AppState? lastPersistedState,
    required AppState newState,
  }) async {
    // Save newState.
  }

  @override
  Future<void> deleteState() async {}
}

Future<void> main() async {
  final persistor = AppPersistor();
  final store = Store<AppState>(
    initialState: await persistor.readState() ?? const AppState(),
    persistor: persistor,
  );
  // runApp(...)
}
```

For simple files, `LocalJsonPersist` reads and writes JSON with `dart:io`:

```dart
import 'package:lean_redux/local_json_persist.dart';
import 'package:lean_redux/local_persist.dart';

Future<void> main() async {
  // For example with path_provider, added to your app.
  LocalPersist.setBaseDirectory(await getApplicationDocumentsDirectory());

  final file = LocalJsonPersist('settings');
  await file.save({'theme': 'dark'});
  final settings = await file.load(); // {theme: dark}
}
```

## Tooling

- **Analyzer plugin.** [lean_redux_lints](lean_redux_lints) has the two warnings from
  [Install](#install). It needs Dart 3.10 or newer, and its
  [README](lean_redux_lints/README.md) lists what to know on older Flutter versions.
- **VS Code snippets.** Copy
  [`snippets/lean_redux.code-snippets`](snippets/lean_redux.code-snippets) to your
  project's `.vscode` folder. `lrstate`, `lraction`, `lrasync`, `lrconnector`,
  `lrfactory` and `lrvm` write each part of the Quick start. A test compiles every
  snippet, so they can't drift from the API.
- **AI agents.** The package ships an [Agent Skill](https://agentskills.io) in
  [`skill/lean-redux`](skill/lean-redux) with the rules, the mixins and how to test.
  For Claude Code, copy it with
  `cp -R ~/.pub-cache/hosted/pub.dev/lean_redux-<version>/skill/lean-redux .claude/skills/`.

## Project signals

These are facts you can check. Each one links to its evidence.

| Signal | What it means | Evidence |
|---|---|---|
| Dependencies | Only `flutter` and `meta`, and the Flutter SDK already brings `meta`. CI fails if anything else reaches your app | [`tool/check_dependencies.dart`](tool/check_dependencies.dart), [`test/pubspec_test.dart`](test/pubspec_test.dart) |
| Line coverage | More than 99% of `lib/`. CI fails below 99% | [CI coverage job](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| Platforms | The tests pass on Linux, macOS and Windows, and the web tests in Chrome. On the oldest supported Flutter (3.38.1, with Dart 3.10), on 3.44, and on the latest stable | [CI test matrix](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| README examples | Every snippet in this README compiles and runs as a test | [`test/readme_example_test.dart`](test/readme_example_test.dart), [`test/readme_async_example_test.dart`](test/readme_async_example_test.dart), [`test/readme_inspector_example_test.dart`](test/readme_inspector_example_test.dart) |
| pub.dev score | 160 of 160 pub points. CI runs pana, the tool pub.dev uses, on the latest stable Flutter and fails below 160 | [CI pub.dev score job](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| Signed releases | Releases are published from CI with a short-lived token, no stored secret. Each archive on pub.dev, from 2.0.1 on, has a signed SLSA build provenance. Download `https://pub.dev/api/archives/lean_redux-<version>.tar.gz` and run `gh attestation verify lean_redux-<version>.tar.gz --repo EduardoYamauchi/lean_redux` | [`publish.yml`](.github/workflows/publish.yml), [attestations](https://github.com/EduardoYamauchi/lean_redux/attestations) |
| Repository health | OpenSSF Scorecard runs weekly and on every push | [Scorecard report](https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux) |
| Vulnerability reports | Report privately, not in a public issue | [SECURITY.md](SECURITY.md) |

### Speed

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/benchmark.png" width="100%"
       alt="lean_redux 3.0.0 in a release build on an Apple M2 Max: a sync action takes 81 ns, down from 89 ns in 2.0.0, so 100,000 fit in a 120 FPS frame and 12 million run per second. An async action takes 559 ns, down from 585 ns, so 14,000 fit in a frame and 1.7 million run per second.">
</p>

A frame at 120 FPS lasts 8.3 ms. In a release build, lean_redux runs 100,000 sync
actions in that time, or 14,000 async ones that each wait on the event loop. A
busy screen dispatches a handful per frame.

| Update | Time | Per second | Per 120 FPS frame |
|---|---|---|---|
| Sync action | 81 ns | 12,000,000 | 100,000 |
| Async action | 559 ns | 1,700,000 | 14,000 |

Each update also records the action's status for `isWaiting` and `isFailed`, and runs
`before`, `after`, error handling and the observers. One listener is attached, and each
number is the median of 7 rounds. Measured with lean_redux 3.0.0 in a release build, on
an Apple M2 Max with macOS 27.2.1, Flutter 3.44.0 and Dart 3.12.0, on 2026-12-12. Run
it yourself on a Mac with Apple silicon with `benchmark/tool/run_aot_benchmark.sh`.

An action class with type parameters of its own, like `LoadAction<T>`, costs about
290 ns more per dispatch in a release build, because reading the `runtimeType` of such
an instance is slow there. Extending a generic class costs nothing extra, so
`class LoadUserAction extends AppAction` is as fast as the table (measured on
2026-12-11).

### Dependency footprint

lean_redux adds one package to a new Flutter app: itself. Check it with
`dart run benchmark/tool/dependency_footprint.dart`.

## Contributing

Ask questions and share ideas in [GitHub Discussions](https://github.com/EduardoYamauchi/lean_redux/discussions).
Report bugs in [GitHub issues](https://github.com/EduardoYamauchi/lean_redux/issues).
Pull requests are welcome: [CONTRIBUTORS.md](CONTRIBUTORS.md) explains how to build,
test and release, and names the people behind this code. Report security problems as
described in [SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).

lean_redux is based on [async_redux](https://pub.dev/packages/async_redux) by Marcelo
Glasberg, which builds on the original [redux](https://pub.dev/packages/redux) and
[flutter_redux](https://pub.dev/packages/flutter_redux) by Brian Egan and John Ryan.
The licenses of the code lean_redux builds on are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
