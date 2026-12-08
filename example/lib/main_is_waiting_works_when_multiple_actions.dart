import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

/// This example shows that `isWaiting` works when you pass it a list of
/// action types. While either [IncrementAction] or [MultiplyAction] is
/// running, both buttons show a spinner and are disabled.
void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    var store = Store<AppState>(initialState: AppState(counter: 0));
    store.onChange.listen(print);

    return MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: StoreProvider(store: store, child: const MyHomePageConnector()),
    );
  }
}

/// This widget is a connector. It connects the store to the dumb-widget.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Vm>(
      vm: _Factory.new,
      shouldUpdateModel: (s) => s.counter >= 0,
      builder: (context, vm) => MyHomePage(
        title: 'IsWaiting works when multiple actions',
        counter: vm.counter,
        isCalculating: vm.isCalculating,
        increment: vm.increment,
        multiply: vm.multiply,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    // True while any of the given action types is running.
    isCalculating: isWaiting([IncrementAction, MultiplyAction]),
    increment: () => dispatch(IncrementAction()),
    multiply: () => dispatch(MultiplyAction()),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.isCalculating,
    required this.increment,
    required this.multiply,
  }) : super(equals: [counter, isCalculating]);

  final int counter;
  final bool isCalculating;
  final VoidCallback increment, multiply;
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({
    super.key,
    required this.title,
    required this.counter,
    required this.isCalculating,
    required this.increment,
    required this.multiply,
  });

  final String title;
  final int counter;
  final bool isCalculating;
  final VoidCallback increment, multiply;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(title),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Result:'),
            Text('$counter', style: Theme.of(context).textTheme.headlineMedium),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            onPressed: isCalculating ? null : increment,
            elevation: isCalculating ? 0 : 6,
            backgroundColor: isCalculating ? Colors.grey[300] : Colors.blue,
            child: isCalculating
                ? const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: CircularProgressIndicator(),
                  )
                : const Icon(Icons.add),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            onPressed: isCalculating ? null : multiply,
            elevation: isCalculating ? 0 : 6,
            backgroundColor: isCalculating ? Colors.grey[300] : Colors.blue,
            child: isCalculating
                ? const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: CircularProgressIndicator(),
                  )
                : const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

class AppState {
  final int counter;

  AppState({required this.counter});

  AppState copy({int? counter}) => AppState(counter: counter ?? this.counter);

  @override
  String toString() {
    return '.\n.\n.\nAppState{counter: $counter}\n.\n.\n';
  }
}

/// This action waits 1 second, then increments the counter.
class IncrementAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    await Future.delayed(const Duration(seconds: 1));
    return AppState(counter: state.counter + 1);
  }
}

/// This action waits 1 second, then doubles the counter.
class MultiplyAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    await Future.delayed(const Duration(seconds: 1));
    return AppState(counter: state.counter * 2);
  }
}
