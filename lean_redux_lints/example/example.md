# Example

Enable the plugin in the `analysis_options.yaml` at the root of your app:

```yaml
plugins:
  lean_redux_lints: ^0.1.0
```

Restart the Dart analysis server, then try this file:

```dart
import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

class AppState {
  AppState(this.count);

  final int count;
}

// action_name_suffix: the name must end with Action.
class Increment extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState(state.count + 1);
}

class CounterPage extends StatelessWidget {
  const CounterPage({super.key, required this.store});

  final Store<AppState> store;

  @override
  Widget build(BuildContext context) => TextButton(
    // avoid_store_in_widgets, twice: the widget reads the state and
    // dispatches through the store.
    onPressed: () => store.dispatch(Increment()),
    child: Text('${store.state.count}'),
  );
}
```

`dart analyze` prints:

```text
warning - lib/main.dart:11:7 - The action class 'Increment' doesn't end with 'Action'. Rename it to end with 'Action', like 'IncrementAction'. - action_name_suffix
warning - lib/main.dart:25:22 - Widgets shouldn't use the store directly. Use a StoreConnector with a VmFactory, and give the widget only data and callbacks. - avoid_store_in_widgets
warning - lib/main.dart:26:20 - Widgets shouldn't use the store directly. Use a StoreConnector with a VmFactory, and give the widget only data and callbacks. - avoid_store_in_widgets
```

The fixed version renames the action and moves the store access into a
`VmFactory`. The widget only gets data and a callback:

```dart
class IncrementAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState(state.count + 1);
}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) =>
        CounterButton(count: vm.count, onIncrement: vm.onIncrement),
  );
}

class _Factory extends VmFactory<AppState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    count: state.count,
    onIncrement: () => dispatch(IncrementAction()),
  );
}

class _Vm extends Vm {
  _Vm({required this.count, required this.onIncrement})
    : super(equals: [count]);

  final int count;
  final VoidCallback onIncrement;
}

class CounterButton extends StatelessWidget {
  const CounterButton({
    super.key,
    required this.count,
    required this.onIncrement,
  });

  final int count;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: onIncrement, child: Text('$count'));
}
```
