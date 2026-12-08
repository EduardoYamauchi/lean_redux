import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<int> store;

/// This example shows how to provide an environment to the Store, to help
/// with dependency injection. The environment is a container for the
/// injected services. We can have many environment implementations, one
/// for production, others for tests etc. In this case, we're using the [EnvironmentImpl].
/// We extend [VmFactory] and [ReduxAction] to provide typed access to the [Environment].
///
void main() {
  store = Store<int>(initialState: 0, environment: EnvironmentImpl());
  runApp(const MyApp());
}

/// The environment is a container for the injected services.
abstract class Environment {
  int incrementer(int value, int amount);

  int limit(int value);
}

/// We can have many environment implementations, one for production,
/// others for tests etc. In this case, we're using the [EnvironmentImpl].
class EnvironmentImpl implements Environment {
  @override
  int incrementer(int value, int amount) => value + amount;

  /// We'll limit the counter at 5.
  @override
  int limit(int value) => min(value, 5);
}

/// We extend [VmFactory] to provide typed access to the [Environment].
abstract class AppFactory<T extends Widget?, Model extends Vm>
    extends VmFactory<int, T, Model> {
  AppFactory([super.connector]);

  @override
  Environment get env => super.env as Environment;
}

/// We extend [ReduxAction] to provide typed access to the [Environment].
/// All the actions of the app extend [AppAction].
abstract class AppAction extends ReduxAction<int> {
  @override
  Environment get env => super.env as Environment;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<int>(
    store: store,
    child: const MaterialApp(home: CounterConnector()),
  );
}

/// This action increments the counter by [amount], using the environment.
class IncrementAction extends AppAction {
  final int amount;

  IncrementAction({required this.amount});

  @override
  int reduce() => env.incrementer(state, amount);
}

/// This widget is a connector.
/// It connects the store to [CounterWidget] (the dumb-widget).
/// Each time the state changes, it creates a view-model, and compares it
/// with the view-model created with the previous state.
/// Only if the view-model changed, the connector rebuilds.
class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<int, _Vm>(
      vm: _Factory.new,
      builder: (BuildContext context, _Vm vm) =>
          CounterWidget(counter: vm.counter, onIncrement: vm.onIncrement),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
/// It extends [AppFactory], so it has typed access to the environment.
class _Factory extends AppFactory<CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: env.limit(state),
    onIncrement: () => dispatch(IncrementAction(amount: 1)),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({required this.counter, required this.onIncrement})
    : super(equals: [counter]);

  final int counter;
  final VoidCallback onIncrement;
}

/// This is the "dumb-widget". It has no notion of the store, the state, the
/// connector or the view-model. It just gets the parameters it needs to display
/// itself, and callbacks it should call when reacting to the user interface.
class CounterWidget extends StatelessWidget {
  const CounterWidget({
    super.key,
    required this.counter,
    required this.onIncrement,
  });

  final int counter;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dependency Injection Example')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'You have pushed the button this many times:\n'
              '(limited to 5)',
              textAlign: TextAlign.center,
            ),
            Text('$counter', style: const TextStyle(fontSize: 30)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: onIncrement,
        child: const Icon(Icons.add),
      ),
    );
  }
}
