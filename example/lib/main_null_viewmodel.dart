import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<int> store;

/// This example shows a counter and a button. It's similar to the `main.dart`
/// example. However when the counter is `5` the view-model created by the
/// factory's `fromStore()` will be `null`.
///
/// The `StoreConnector` accepts `null` view-models. And when it gets a `null`
/// view-model it simply replaces the screen with a `ViewModel is null` text.
///
void main() {
  store = Store<int>(initialState: 0);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<int>(
    store: store,
    child: const MaterialApp(home: CounterConnector()),
  );
}

/// This action increments the counter by [amount].
class IncrementAction extends ReduxAction<int> {
  final int amount;

  IncrementAction({required this.amount});

  @override
  int reduce() => state + amount;
}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) {
    //
    // 1) The StoreConnector uses `_Vm?` instead of `_Vm`.
    return StoreConnector<int, _Vm?>(
      vm: _Factory.new,
      //
      // 2) The builder uses `_Vm?` instead of `_Vm`.
      builder: (BuildContext context, _Vm? vm) {
        return (vm == null)
            ? const Material(child: Center(child: Text("ViewModel is null")))
            : CounterWidget(counter: vm.counter, onIncrement: vm.onIncrement);
      },
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<int, CounterConnector, _Vm> {
  //
  // 3) The `fromStore` method returns `_Vm?` instead of `_Vm`.
  @override
  _Vm? fromStore() {
    return (state == 5)
        ? null
        : _Vm(
            counter: state,
            onIncrement: () => dispatch(IncrementAction(amount: 1)),
          );
  }
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({required this.counter, required this.onIncrement})
    : super(equals: [counter]);

  final int counter;
  final VoidCallback onIncrement;
}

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
      appBar: AppBar(title: const Text('Null ViewModel Example')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('You have pushed the button this many times:'),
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
