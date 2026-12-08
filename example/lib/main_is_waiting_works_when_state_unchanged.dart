import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

/// This example shows that `isWaiting` works even when the action being
/// waited for doesn't change the state. [IncrementAction] returns `null`
/// (no state change), and dispatches [DoIncrementAction] to do the actual
/// increment. The button still shows a spinner while [IncrementAction] runs.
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
        title: 'IsWaiting works when state unchanged',
        counter: vm.counter,
        isIncrementing: vm.isIncrementing,
        increment: vm.increment,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    isIncrementing: isWaiting(IncrementAction),
    increment: () => dispatch(IncrementAction()),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.isIncrementing,
    required this.increment,
  }) : super(equals: [counter, isIncrementing]);

  final int counter;
  final bool isIncrementing;
  final VoidCallback increment;
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({
    super.key,
    required this.title,
    required this.counter,
    required this.isIncrementing,
    required this.increment,
  });

  final String title;
  final int counter;
  final bool isIncrementing;
  final VoidCallback increment;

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
            const Text('You pushed the button:'),
            Text('$counter', style: Theme.of(context).textTheme.headlineMedium),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: isIncrementing ? null : increment,
        elevation: isIncrementing ? 0 : 6,
        backgroundColor: isIncrementing ? Colors.grey[300] : Colors.blue,
        child: isIncrementing
            ? const Padding(
                padding: EdgeInsets.all(16.0),
                child: CircularProgressIndicator(),
              )
            : const Icon(Icons.add),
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

/// This action doesn't change the state itself. It dispatches
/// [DoIncrementAction], waits a bit, and returns `null`.
class IncrementAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    dispatch(DoIncrementAction());
    await Future.delayed(const Duration(milliseconds: 1250));
    return null;
  }
}

/// This action increments the counter.
class DoIncrementAction extends ReduxAction<AppState> {
  @override
  AppState? reduce() {
    return AppState(counter: state.counter + 1);
  }
}
