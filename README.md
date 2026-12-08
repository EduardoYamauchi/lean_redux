<p align="center">
  <img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/header.png" width="100%"
       alt="lean_redux. Minimal, secure and tested code. Fast, and free of dependency problems. 1 package added to your app, 99%+ line coverage enforced in CI, 43k actions per 120 FPS frame, 6 platforms, Dart 3.10+.">
</p>

<p align="center">
  <a href="https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml"><img src="https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml/badge.svg?branch=main" alt="build"></a>
  <a href="https://codecov.io/gh/EduardoYamauchi/lean_redux"><img src="https://codecov.io/gh/EduardoYamauchi/lean_redux/graph/badge.svg" alt="codecov"></a>
  <a href="https://github.com/EduardoYamauchi/lean_redux/blob/main/LICENSE"><img src="https://raw.githubusercontent.com/EduardoYamauchi/lean_redux/main/doc/images/license_badge.png" height="20" alt="license: MIT"></a>
</p>

<p align="center">
  <a href="https://pub.dev/packages/lean_redux">pub.dev</a> &nbsp;·&nbsp;
  <a href="#benchmarks">Benchmarks</a> &nbsp;·&nbsp;
  <a href="#project-signals">Project signals</a> &nbsp;·&nbsp;
  <a href="https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux">OpenSSF Scorecard</a> &nbsp;·&nbsp;
  <a href="https://github.com/EduardoYamauchi/lean_redux/blob/main/CHANGELOG.md">Changelog</a>
</p>

Redux state management for Flutter, with sync and async actions, and nothing in your
dependency tree that Flutter doesn't already bring.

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
  lean_redux: ^1.1.0
```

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
| Platforms | The tests pass on Linux, macOS and Windows, and the web tests in Chrome. On the oldest supported Flutter (3.38.1, with Dart 3.10) and on 3.44 | [CI test matrix](https://github.com/EduardoYamauchi/lean_redux/actions/workflows/ci.yml) |
| README examples | Every snippet in this README compiles and runs as a test | [`test/readme_example_test.dart`](test/readme_example_test.dart) |
| Static analysis | Zero analyzer issues, with infos treated as errors | [`analysis_options.yaml`](analysis_options.yaml) |
| Supply chain | Every GitHub Action is pinned to a commit hash and kept current by Dependabot. CI installs Flutter from the official repository at a fixed tag | [`.github`](.github) |
| Repository health | OpenSSF Scorecard runs weekly and on every push | [Scorecard report](https://securityscorecards.dev/viewer/?uri=github.com/EduardoYamauchi/lean_redux) |
| Vulnerability reports | Report privately, not in a public issue | [SECURITY.md](SECURITY.md) |
| Benchmarks | Anyone can run them, and CI runs them on every push | [`benchmark/`](benchmark) |

## Benchmarks

### Dependency footprint

Every package in your app is code you trust. This is how many packages each library
adds to a new Flutter app, counting the library itself, on top of what the Flutter SDK
already brings. Fewer is better.

| Library | Version | Packages added |
|---|---|---|
| lean_redux | 1.1.0 | 1 |
| flutter_redux | 0.10.0 | 2 |
| provider | 6.1.5+1 | 2 |
| get | 4.7.3 | 2 |
| signals_flutter | 7.1.0 | 3 |
| flutter_bloc | 9.1.2 | 4 |
| flutter_mobx | 2.3.0 | 4 |
| flutter_riverpod | 3.5.0 | 28 |
| async_redux | 29.3.2 | 45 |

flutter_redux and flutter_mobx are counted together with redux and mobx, which you
need to use them. flutter_riverpod 3.5.0 depends on `flutter_test`, which brings the
test framework along. Measured on 2026-12-08 with Flutter 3.44.0. Run it yourself:

```bash
dart run benchmark/tool/dependency_footprint.dart
```

### Speed

**Built for 120 FPS.** A frame at 120 FPS lasts 8.3 ms. In that time lean_redux can run
43,000 sync actions, or 9,200 async ones that each wait on the event loop. A busy screen
dispatches a handful of actions per frame, so the store never gets in the way of the
frame. Your app spends its frames drawing.

It keeps the action lifecycle of async_redux and runs it faster: about 1.6 times as many
sync updates per frame as async_redux 29.3.2, and 1.35 times as many async ones.

Each lean_redux update does more than a bare state change: it records the action's
status, so view models can ask `isWaiting` and `isFailed` without extra fields in your
state, and it runs `before`, `after`, error handling and the action observers.

Updates that fit in one 120 FPS frame, with one listener attached, median of 7 rounds.
Higher is better:

| Library | Sync updates per frame | Async updates per frame |
|---|---|---|
| **lean_redux 1.1.0** | **43,000** | **9,200** |
| async_redux 29.3.2 | 27,000 | 6,800 |
| redux 5.0.0 | 410,000 | 20,000 |
| bloc (Cubit) 9.2.2 | 470,000 | 20,000 |
| riverpod (Notifier) 3.5.0 | 5,600 | 3,700 |
| ValueNotifier | 480,000 | 24,000 |

Every library in the table runs at 120 FPS with room to spare. The benchmark prints the
time per update too.

Measured on an Apple M2 Max with macOS 27.2.1, Flutter 3.44.0 and Dart 3.12.0, on
2026-12-08. The benchmark runs under `flutter test`, in JIT mode, so compare the rows
with each other rather than with a release build. The timed loop runs in the root zone,
as app code does, because the test zone adds about 2 µs to every `await`. CI runs it on every push. Run it
yourself:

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

CI runs these on Linux, macOS and Windows, on the oldest supported Flutter (3.38.1, with Dart 3.10) and on
3.44, plus the web tests in Chrome, the coverage floor and the benchmarks.

To release, set `version` in `pubspec.yaml`, add the entry to `CHANGELOG.md`, merge, then
push a tag with the same version:

```bash
git tag v1.2.3 && git push origin v1.2.3
```

The images in `doc/images` are rendered from the HTML in `doc/images/src` with
`tool/render_images.sh`.

The [publish workflow](.github/workflows/publish.yml) checks that the tag matches
`pubspec.yaml` and publishes to pub.dev. It holds no secret: pub.dev trusts a
short-lived GitHub token that only this repository can get for a version tag.

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTORS.md](CONTRIBUTORS.md) for how to
contribute and for the people behind this code. Report security problems as described in
[SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).

lean_redux is based on [async_redux](https://pub.dev/packages/async_redux) by Marcelo
Glasberg, which builds on the original [redux](https://pub.dev/packages/redux) and
[flutter_redux](https://pub.dev/packages/flutter_redux) by Brian Egan and John Ryan.
The licenses of the code lean_redux builds on are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
