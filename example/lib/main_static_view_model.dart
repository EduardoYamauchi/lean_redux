import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<int> store;

/// This example shows how to use the same view-model architecture of the
/// flutter_redux package. This is specially useful if you are migrating
/// from flutter_redux.
///
/// Here, you use the `StoreConnector`'s `converter` parameter,
/// instead of the `vm` parameter. There is no factory: the view-model
/// (which may or may not extend `Vm`) has a static method, usually named
/// `fromStore`, that creates it from the store:
///
/// `converter: _Vm.fromStore`.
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

/// This widget is a connector. It connects the store to the dumb-widget.
class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<int, _Vm>(
      converter: _Vm.fromStore,
      builder: (BuildContext context, _Vm vm) =>
          CounterWidget(counter: vm.counter, onIncrement: vm.onIncrement),
    );
  }
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({required this.counter, required this.onIncrement})
    : super(equals: [counter]);

  final int counter;
  final VoidCallback onIncrement;

  /// Static factory called by the StoreConnector's converter parameter.
  static _Vm fromStore(Store<int> store) => _Vm(
    counter: store.state,
    onIncrement: () => store.dispatch(IncrementAction(amount: 1)),
  );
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
      appBar: AppBar(
        title: const Text('Static Factory ViewModel Example'),
        backgroundColor: Colors.green,
      ),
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
        backgroundColor: Colors.green,
        child: const Icon(Icons.add),
      ),
    );
  }
}
