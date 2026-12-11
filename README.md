<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/header.png" width="100%"
       alt="lean_redux. Minimal, secure and tested code. Fast, and free of dependency problems. 1 package added to your app, 99%+ line coverage enforced in CI, 93k actions per 120 FPS frame, 6 platforms, Dart 3.10+.">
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
  <a href="#speed"><img src="https://img.shields.io/badge/release%20build-93k%20actions%20per%20frame-0175c2" alt="release build: 93k actions per frame"></a>
</p>

<p align="center">
  <a href="https://yamauchi.dev/lean_redux">Website</a> &nbsp;·&nbsp;
  <a href="https://pub.dev/packages/lean_redux">pub.dev</a> &nbsp;·&nbsp;
  <a href="#benchmarks">Benchmarks</a> &nbsp;·&nbsp;
  <a href="#project-signals">Project signals</a> &nbsp;·&nbsp;
  <a href="https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux">OpenSSF Scorecard</a> &nbsp;·&nbsp;
  <a href="https://github.com/EduardoYamauchi/lean_redux/blob/main/CHANGELOG.md">Changelog</a>
</p>

**Predictable state for Flutter, in one package.**

lean_redux is Redux for Flutter, with sync and async actions. Your app gets no package
from it that Flutter doesn't already bring.

- **One package.** The only dependencies are `flutter` and `meta`, and Flutter already
  brings `meta`. CI fails if anything else gets in. [Footprint](#dependency-footprint)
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

The [Quick start](#quick-start) builds a full screen step by step.

There is one way data flows, and one way the state changes:

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/state_flow.png" width="100%"
       alt="State goes to the view model through a StoreConnector. The view model gives data and callbacks to a dumb widget. On a tap, the widget's callback dispatches an action. The action's reduce returns the new state.">
</p>

The view model reads the state and hands data and callbacks to a widget that only
displays them. When the user taps something, the widget calls a callback, the callback
dispatches an action, and the action changes the state. Only actions change the state,
sync or async. Widgets never touch the store.

```dart
class IncrementAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => state.copy(counter: state.counter + 1);
}
```

## Install

```bash
flutter pub add lean_redux
```

Or add it to `pubspec.yaml`:

```yaml
dependencies:
  lean_redux: ^2.2.3
```

Stable versions come from the `main` branch. Dev versions, like `2.3.0-dev.1`, come from
`dev` and carry what the next stable version will have. pub.dev lists them apart, and an
app gets one only when its constraint asks for it, as in `lean_redux: ^2.3.0-dev.1`.

```dart
import 'package:lean_redux/lean_redux.dart';
```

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

[`example`](example) has three apps. The counter is the code above as a whole app,
with a fake server that fails now and then. The sign-up form validates every field as
you type and shows what the server answers. Both come with tests.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_counter.gif" width="45%"
       alt="The counter example: each tap on the plus button shows a spinner and then a fact about the number. At 5 the server fails, the error shows with a Retry button, and Retry loads the fact.">
  &nbsp;
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_sign_up.gif" width="45%"
       alt="The sign-up example: tapping Sign up on an empty form shows an error under each field. Filling the fields clears them, the server refuses a taken email, and a new email signs up.">
</p>

The third is a whole app: a task list with loading and error states, retries,
optimistic updates, search, navigation, persistence and tests. Its README maps each
feature to the file that uses it.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_tasks.gif" width="45%"
       alt="The example app: adding a task, checking one off, filtering by Active and Done, searching, and opening a task to mark it done.">
  &nbsp;
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/example_errors.gif" width="45%"
       alt="The example app with a failing server: the refresh retries and then shows an error banner, a check mark goes back, a failed delete opens a dialog, and Retry brings the list back.">
</p>

On the right, the server fails on purpose. The refresh retries before it shows the
error, the check mark goes back, the failed delete opens a dialog, and Retry brings the
list back once the server answers again.

### Analyzer plugin

[lean_redux_lints](lean_redux_lints) is an analyzer plugin with two warnings. One
catches an action class whose name doesn't end in `Action`, and the other catches a
widget that reads the store or dispatches through it instead of using a view model.
Enable it in your `analysis_options.yaml`, not in `pubspec.yaml`, so it never becomes a
dependency of your app:

```yaml
plugins:
  lean_redux_lints: ^0.1.0
```

Then restart the Dart analysis server. Your editor and `dart analyze` show the
warnings. It needs Dart 3.10 or newer, and its
[README](lean_redux_lints/README.md) lists what to know on older Flutter versions.

### VS Code snippets

[`snippets/lean_redux.code-snippets`](snippets/lean_redux.code-snippets) has snippets for
the parts above. Put it in your project's `.vscode` folder:

```bash
mkdir -p .vscode
curl -o .vscode/lean_redux.code-snippets \
  https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/snippets/lean_redux.code-snippets
```

| Prefix | Writes |
|---|---|
| `lrstate` | An immutable state class with `copy` |
| `lraction` | A sync action |
| `lrasync` | An async action |
| `lrconnector` | A connector with its factory, view model and dumb widget |
| `lrfactory` | A factory with a loading flag, an error and a callback |
| `lrvm` | The view model that goes with `lrfactory` |

Action names already end in `Action`, so you type only the first part. A test expands
every snippet with its default values and the analyzer checks the result, so the
snippets can't drift from the API.

### Using an AI agent

The package ships an [Agent Skill](https://agentskills.io) in
[`skill/lean-redux`](skill/lean-redux). It teaches coding agents the rules above, the
mixins and how to test, so they don't reach for async_redux APIs that lean_redux
dropped. For Claude Code, copy it into your project:

```bash
mkdir -p .claude/skills
cp -R ~/.pub-cache/hosted/pub.dev/lean_redux-<version>/skill/lean-redux .claude/skills/
```

Other agents that read Agent Skills take the same folder.

## Why lean_redux

**One way to change the state.** Widgets get data and callbacks from a view model, and
only actions change the state. There are no shortcuts that let a widget read the store
or dispatch on its own, so every screen in your app follows the same shape.

**Your dependency tree stays yours.** The only dependencies are `flutter` and `meta`, and
`meta` is already pinned by the Flutter SDK. Adding lean_redux adds zero packages to your
app. Every package you install is code you trust, so fewer packages means fewer ways in
for a supply-chain attack. CI fails if a dependency ever sneaks in.

**Async is the default case.** Loading data, saving forms and retrying requests are
plain `async` methods. Waiting and failure states come for free.

**Easy to test.** Create a store, dispatch, check the state. No widgets, no mocks
required.

**Batteries included, as code you can read.** Debounce, throttle, retries, optimistic
updates and internet checks ship as mixins in the package itself.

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

The dialog is built with Flutter's widgets layer, so lean_redux doesn't need Material
or Cupertino. It follows the platform and dark mode, not your theme. To show your own
dialog, pass `onShowUserExceptionDialog`.

To show the error inline instead of in a dialog, throw
`const UserException('Name is required').noDialog` and pass
`exceptionFor(SaveNameAction)?.message` from the view model to the widget.

Other errors are thrown as usual. To turn them into a `UserException`, override
`wrapError` in the action, or pass `globalWrapError` to the store to handle all actions.

## Action lifecycle

Besides `reduce`, an action can override:

- `before()` runs first. If it throws, `reduce` doesn't run.
- `after()` always runs at the end, even when the action fails. Good for cleanup.
- `abortDispatch()` returns `true` to skip the action entirely.
- `wrapError(error, stackTrace)` turns an error into another one, or returns `null` to
  swallow it.

`dispatch` returns right away. `dispatchAndWait` returns a `Future` that completes when
the action finishes, with an `ActionStatus` saying whether it worked.

## Mixins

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

The internet mixins ask `store.internetChecker`. The default uses only the Dart SDK
(network interfaces on mobile and desktop, `navigator.onLine` on the web). Plug in your
own check if you need one:

```dart
store.internetChecker = () async => myBackendIsReachable();
```

## Testing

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

For actions that call other actions, `StoreTester` records every dispatch, and
`MockStore` replaces chosen actions with mocks. In tests, set
`store.forceInternetOnOffSimulation = () => false` to simulate being offline.

## Inspecting the state

Open the Flutter inspector in DevTools and select a widget:

- `StoreProvider` shows the current state, the actions running, `dispatchCount`,
  `reduceCount` and `stateTimestamp`.
- Each `StoreConnector` is one node in the tree. Its state shows the view model, and for
  a `Vm`, the fields in `equals`.

The state shows as its `toString()`. To expand its fields in the inspector, mix
`Diagnosticable` into your state class and list the fields in `debugFillProperties`:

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

The inspector reads these values only when you look, and release builds skip them.

## DevTools

lean_redux adds a **lean_redux** tab to Flutter DevTools. Run your app in debug mode, open
DevTools, and enable the extension the first time it asks.

<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/devtools.gif" width="100%"
       alt="The example app next to the lean_redux DevTools tab: each tap shows up as an action, selecting AddTodoAction opens the state after it with the new task highlighted, and a failed LoadTodosAction shows its error.">
</p>

- The action list shows every dispatch as it happens, newest first, with its duration
  and whether it failed. An error that `wrapError` swallowed gets a warning icon.
- Select an action to see its error and the state after it, with the fields it changed
  highlighted and open. Async actions show only what their own reducer changed.
- **Current state** shows the store as it is now. With more than one store, pick it at
  the top.

Any state class works. Fields come from the VM service, so the tab does not need a
`toString`, `Diagnosticable` or `toJson`.

With the tab closed, each dispatch costs the app two static checks. With it open, each
action sends two small events, and every store keeps its last 200 states so you can open
any of them. Release builds leave all of it out.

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

For simple files, `LocalJsonPersist` reads and writes JSON with `dart:io`. Tell it where
to save once, at startup:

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

## Project signals

These are facts you can check. Each one links to its evidence.

| Signal | What it means | Evidence |
|---|---|---|
| Dependencies | Only `flutter` and `meta`, and the Flutter SDK already brings `meta`. CI fails if anything else reaches your app | [`tool/check_dependencies.dart`](tool/check_dependencies.dart), [`test/pubspec_test.dart`](test/pubspec_test.dart) |
| One way to change the state | Widgets get data and callbacks from a view model, and only actions change the state. Debug builds reject an action whose name doesn't end with `Action` | [`test/action_suffix_test.dart`](test/action_suffix_test.dart), [`test/readme_example_test.dart`](test/readme_example_test.dart) |
| Line coverage | More than 99% of `lib/`. CI fails below 99% | [CI coverage job](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| Platforms | The tests pass on Linux, macOS and Windows, and the web tests in Chrome. On the oldest supported Flutter (3.38.1, with Dart 3.10), on 3.44, and on the latest stable | [CI test matrix](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| Editor snippets | Each VS Code snippet, expanded, compiles and passes the analyzer | [`test/snippets_test.dart`](test/snippets_test.dart) |
| Analyzer plugin | Each rule has tests for what it reports and what it leaves alone, and CI runs the plugin on the example app | [`lean_redux_lints/test`](lean_redux_lints/test) |
| README examples | Every snippet in this README compiles and runs as a test | [`test/readme_example_test.dart`](test/readme_example_test.dart), [`test/readme_async_example_test.dart`](test/readme_async_example_test.dart), [`test/readme_inspector_example_test.dart`](test/readme_inspector_example_test.dart) |
| Static analysis | Zero analyzer issues, with infos treated as errors | [`analysis_options.yaml`](analysis_options.yaml) |
| pub.dev score | 160 of 160 pub points. CI runs pana, the tool pub.dev uses, on the latest stable Flutter and fails below 160 | [CI pub.dev score job](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| Supply chain | Every GitHub Action is pinned to a commit hash and kept current by Dependabot. CI installs Flutter from the official repository at a fixed tag, except the pub.dev score job and one test run per platform, which track the latest stable on purpose | [`.github`](.github) |
| Signed releases | Releases are published from CI with a short-lived token, no stored secret. Each archive on pub.dev, from 2.0.1 on, has a signed SLSA build provenance. Download `https://pub.dev/api/archives/lean_redux-<version>.tar.gz` and run `gh attestation verify lean_redux-<version>.tar.gz --repo EduardoYamauchi/lean_redux` | [`publish.yml`](.github/workflows/publish.yml), [attestations](https://github.com/EduardoYamauchi/lean_redux/attestations) |
| Repository health | OpenSSF Scorecard runs weekly and on every push | [Scorecard report](https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux) |
| Vulnerability reports | Report privately, not in a public issue | [SECURITY.md](SECURITY.md) |
| Benchmarks | Anyone can run them, and CI runs them on every push | [`benchmark/`](benchmark) |

## Benchmarks

### Dependency footprint

Every package in your app is code you trust. lean_redux adds one package to a new
Flutter app: itself. Its only dependencies are `flutter` and `meta`, and the Flutter SDK
already brings `meta`. Check it yourself:

```bash
dart run benchmark/tool/dependency_footprint.dart
```

### Speed

**Built for 120 FPS.** A frame at 120 FPS lasts 8.3 ms. In a release build, lean_redux
runs 93,000 sync actions in that time, or 14,000 async ones that each wait on the event
loop. A busy screen dispatches a handful of actions per frame, so the store never gets
in the way of the frame. Your app spends its frames drawing.

| Update | Time | Per second | Per 120 FPS frame |
|---|---|---|---|
| Sync action | 89 ns | 11,000,000 | 93,000 |
| Async action | 585 ns | 1,700,000 | 14,000 |

Each update does more than a bare state change: it records the action's status, so view
models can ask `isWaiting` and `isFailed` without extra fields in your state, and it runs
`before`, `after`, error handling and the action observers. One listener is attached,
and each number is the median of 7 rounds.

An action class with type parameters of its own, like `LoadAction<T>`, costs about
290 ns more per dispatch in a release build: reading the `runtimeType` of such an
instance takes about 180 ns there, against 1 ns for other classes, and lean_redux reads
it to find how the action is built. Extending a generic class costs nothing extra, so
`class LoadUserAction extends AppAction` is as fast as the table above.
`UpdateStateAction` skips that lookup since 2.3.0, and runs in 78 ns. These three numbers
were measured on the same Mac on 2026-12-11.

Measured with lean_redux 2.0.0 in a release build (compiled ahead of time), on an Apple
M2 Max with macOS 27.2.1, Flutter 3.44.0 and Dart 3.12.0, on 2026-12-08. Run it
yourself on a Mac with Apple silicon:

```bash
benchmark/tool/run_aot_benchmark.sh
```

CI runs the same benchmark on every push with `flutter test`, in JIT mode with asserts
on, like a debug build. Those numbers are slower than a release build:

```bash
cd benchmark
flutter test test/dispatch_benchmark_test.dart
```

## Development

```bash
flutter pub get
flutter analyze --fatal-infos --fatal-warnings
flutter test
flutter pub deps --json | dart run tool/check_dependencies.dart
```

CI runs these on Linux, macOS and Windows, on the oldest supported Flutter (3.38.1, with Dart 3.10), on
3.44 and on the latest stable, plus the web tests in Chrome, the coverage floor and the benchmarks.

Work happens on `dev`, and pull requests go there too. `main` moves only when a stable
version ships.

To publish a dev version, set `version` in `pubspec.yaml` to the next version with a
`-dev.N` suffix, add its entry to `CHANGELOG.md`, and tag that commit on `dev`:

```bash
git tag v1.3.0-dev.1 && git push origin v1.3.0-dev.1
```

To publish a stable version, drop the suffix on `dev` and write the entry for the whole
version. Merge `dev` into `main` through a pull request with a merge commit (a squash
would leave the two branches with different histories). Then tag `main` and bring `dev`
up to it:

```bash
git checkout main && git pull && git tag v1.3.0 && git push origin v1.3.0
git checkout dev && git merge --ff-only main && git push origin dev
```

The images in `doc/images` are rendered from the HTML in `doc/images/src` with
`tool/render_images.sh`.

The DevTools extension lives in [`devtools_extension`](devtools_extension). Its build is
not in git. To try it in a local app, build it into `extension/devtools/build`:

```bash
bash tool/build_devtools_extension.sh
```

The [publish workflow](.github/workflows/publish.yml) checks that the tag matches
`pubspec.yaml` and sits on the right branch (`main` for stable, `dev` for dev), builds
the extension and publishes to pub.dev, so the provenance covers the extension too. It
holds no secret: pub.dev trusts a short-lived GitHub token that only this repository can
get for a version tag.

## Contributing

Ask questions and share ideas in [GitHub Discussions](https://github.com/EduardoYamauchi/lean_redux/discussions).
Report bugs in [GitHub issues](https://github.com/EduardoYamauchi/lean_redux/issues).
Pull requests are welcome. See [CONTRIBUTORS.md](CONTRIBUTORS.md) for how to
contribute and for the people behind this code. Report security problems as described in
[SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).

lean_redux is based on [async_redux](https://pub.dev/packages/async_redux) by Marcelo
Glasberg, which builds on the original [redux](https://pub.dev/packages/redux) and
[flutter_redux](https://pub.dev/packages/flutter_redux) by Brian Egan and John Ryan.
The licenses of the code lean_redux builds on are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
