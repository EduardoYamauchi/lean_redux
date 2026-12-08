import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'fake_number_api.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<AppState> store;

/// This example shows a counter, a text description, and a button.
/// When the button is tapped, the counter will increment synchronously,
/// while an async process downloads some text description that relates
/// to the counter number (from a fake API in `fake_number_api.dart`).
///
/// It also shows how to create a [BaseFactory] that all factories of the app
/// extend, so that they don't need to repeat the [AppState] type.
///
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(initialState: state);
  runApp(const MyApp());
}

/// The app state, which in this case is a counter and a description.
@immutable
class AppState {
  final int counter;
  final String description;

  const AppState({required this.counter, required this.description});

  AppState copy({int? counter, String? description}) => AppState(
    counter: counter ?? this.counter,
    description: description ?? this.description,
  );

  static AppState initialState() => const AppState(counter: 0, description: "");

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          counter == other.counter &&
          description == other.description;

  @override
  int get hashCode => counter.hashCode ^ description.hashCode;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: const MaterialApp(home: MyHomePageConnector()),
  );
}

/// This action increments the counter by 1,
/// and then gets some description text relating to the new counter number.
class IncrementAndGetDescriptionAction extends ReduxAction<AppState> {
  //
  // Async reducer.
  // To make it async we simply return Future<AppState> instead of AppState.
  @override
  Future<AppState> reduce() async {
    // First, we increment the counter, synchronously.
    dispatch(IncrementAction(amount: 1));

    // Then, we start and wait for some asynchronous process.
    String description = await fetchNumberFact(state.counter);

    // After we get the response, we can modify the state with it,
    // without having to dispatch another action.
    return state.copy(description: description);
  }
}

/// This action increments the counter by [amount].
class IncrementAction extends ReduxAction<AppState> {
  final int amount;

  IncrementAction({required this.amount});

  // Synchronous reducer.
  @override
  AppState reduce() => state.copy(counter: state.counter + amount);
}

/// The base factory of the app. All factories extend it, so they only need
/// to declare the connector and the view-model types.
abstract class BaseFactory<T extends Widget?, Model extends Vm>
    extends VmFactory<AppState, T, Model> {
  BaseFactory([super.connector]);
}

/// This widget is a connector. It connects the store to the dumb-widget.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Vm>(
      vm: _Factory.new,
      builder: (BuildContext context, _Vm vm) => MyHomePage(
        counter: vm.counter,
        description: vm.description,
        onIncrement: vm.onIncrement,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
/// It extends [BaseFactory] instead of [VmFactory].
class _Factory extends BaseFactory<MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    description: state.description,
    onIncrement: _onIncrement,
  );

  void _onIncrement() {
    dispatch(IncrementAndGetDescriptionAction());

    print('Counter in the view-model = ${vm.counter}');
    print(
      'Counter in the state when the view-model was created = ${state.counter}',
    );
    print('Counter in the current state = ${currentState().counter}');
  }
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.description,
    required this.onIncrement,
  }) : super(equals: [counter, description]);

  final int counter;
  final String description;
  final VoidCallback onIncrement;
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({
    super.key,
    required this.counter,
    required this.description,
    required this.onIncrement,
  });

  final int counter;
  final String description;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Base Factory Example')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('You have pushed the button this many times:'),
            Text('$counter', style: const TextStyle(fontSize: 30)),
            Text(
              description,
              style: const TextStyle(fontSize: 15),
              textAlign: TextAlign.center,
            ),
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
