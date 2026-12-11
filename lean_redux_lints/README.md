# lean_redux_lints

An analyzer plugin for apps that use [lean_redux](https://pub.dev/packages/lean_redux).
It finds two mistakes in your editor and in `dart analyze`, before they reach a
code review or a debug run.

It is built on Dart's official analyzer plugin system, so you enable it in
`analysis_options.yaml` and nothing else. It never enters your app's
dependencies, and nothing of it ships in your app.

## Enable it

Add a top-level `plugins` section to the `analysis_options.yaml` at the root of
your app, then restart the Dart analysis server (in VS Code, run "Dart: Restart
Analysis Server"):

```yaml
plugins:
  lean_redux_lints: ^0.1.0
```

Don't add it to `pubspec.yaml`. The analysis server downloads the plugin and
runs it on its own.

Analyzer plugins need Dart 3.10 (Flutter 3.38) or newer. Two things to know on
older SDKs:

- On Dart 3.10, the analysis server can't start any plugin in a project that
  depends on a package with build hooks. Recent versions of `path_provider`
  pull one in. Dart 3.11 (Flutter 3.41) fixed this, see
  [dart-lang/sdk#62351](https://github.com/dart-lang/sdk/issues/62351).
- Before Flutter 3.50, `flutter analyze` finishes before plugins report, so it
  shows no plugin warnings. `dart analyze` shows them on every supported SDK,
  and so does your editor. The fix is
  [flutter/flutter#190843](https://github.com/flutter/flutter/pull/190843).

## The rules

Both rules are warnings, so both are on as soon as the plugin is enabled.

### action_name_suffix

Every concrete class that extends `ReduxAction`, directly or through your own
base class, must have a name that ends with `Action`. lean_redux asserts this
in debug mode when the action is dispatched. This rule tells you while you type.

```dart
// Warning: the name doesn't end with Action.
class LoadTodos extends AppAction {
  @override
  Future<AppState?> reduce() async => state.copy(todos: await api.load());
}
```

```dart
class LoadTodosAction extends AppAction {
  @override
  Future<AppState?> reduce() async => state.copy(todos: await api.load());
}
```

Private classes count too, so `_LoadAction` is fine and `_Load` is not.
Abstract base classes and mixins are not checked, because they are never
dispatched. Only `ReduxAction` from `package:lean_redux` counts. A class with
the same name from another package is ignored.

### avoid_store_in_widgets

A widget, or a widget's `State`, should not read the store or dispatch through
it. In lean_redux, a `StoreConnector` with a `VmFactory` builds a view model,
and the widget only gets data and callbacks. This rule reports any property
access or method call on a `Store` inside a class that extends `Widget` or
`State`, in `build` or in any other method.

```dart
class TodoCount extends StatelessWidget {
  const TodoCount({super.key, required this.store});

  final Store<AppState> store;

  // Warning: the widget reads the store.
  @override
  Widget build(BuildContext context) => Text('${store.state.todos.length}');
}
```

```dart
class TodoCountConnector extends StatelessWidget {
  const TodoCountConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => TodoCount(count: vm.count),
  );
}

class _Factory extends VmFactory<AppState, TodoCountConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(count: state.todos.length);
}

class TodoCount extends StatelessWidget {
  const TodoCount({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Text('$count');
}
```

`_Vm` is a small `Vm` subclass with a `count` field, as in the lean_redux
README.

Closures you pass to a `StoreConnector` or `StoreProvider` constructor, like
`onInit`, `onDispose` or `converter`, get the store on purpose, so the rule
leaves them alone. Handing the store over as a value, as in
`StoreProvider(store: store, child: ...)`, is fine too. Code outside widgets,
such as a `VmFactory`, `main` or a service class, is never reported.

## Turn a rule off

Set it to `false` under `diagnostics`:

```yaml
plugins:
  lean_redux_lints:
    version: ^0.1.0
    diagnostics:
      avoid_store_in_widgets: false
```

To silence one spot, put the plugin name in front of the rule name:

```dart
// ignore: lean_redux_lints/avoid_store_in_widgets
```

`// ignore_for_file: lean_redux_lints/action_name_suffix` works for a whole
file.

## License

MIT, like lean_redux. See [LICENSE](LICENSE).
