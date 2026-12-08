import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'fake_number_api.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<AppState> store;

/// This example is the same as the one in `main_before_and_after.dart`.
/// However, instead of declaring a `BarrierAction`, it uses the built-in
/// [WaitAction].
///
/// For this to work, the [AppState] must have a [wait] field of type [Wait],
/// and this field must be in the [AppState.copy] method as a named parameter.
///
/// While the async process is running, the action's `before` method will
/// add the action itself as a wait-flag reference:
///
/// ```
/// void before() => dispatch(WaitAction.add(this));
/// ```
///
/// The view-model will read this info from `state.wait` to turn on the
/// modal barrier.
///
/// When the async process finishes, the action's `after` method will
/// remove the action from the wait-flag set:
///
/// ```
/// void after() => dispatch(WaitAction.remove(this));
/// ```
///
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(initialState: state);
  runApp(const MyApp());
}

/// The app state contains a [wait] object of type [Wait].
@immutable
class AppState {
  final int counter;
  final String description;
  final Wait wait;

  const AppState({
    required this.counter,
    required this.description,
    required this.wait,
  });

  /// The copy method has a named [wait] parameter of type [Wait].
  AppState copy({int? counter, String? description, Wait? wait}) => AppState(
    counter: counter ?? this.counter,
    description: description ?? this.description,
    wait: wait ?? this.wait,
  );

  /// The [wait] parameter is instantiated to `Wait()`.
  static AppState initialState() =>
      AppState(counter: 0, description: "", wait: Wait());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          counter == other.counter &&
          description == other.description &&
          wait == other.wait;

  @override
  int get hashCode => counter.hashCode ^ description.hashCode ^ wait.hashCode;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: const MaterialApp(home: MyHomePageConnector()),
  );
}

/// Use it like this:
/// `class MyAction extends ReduxAction<AppState> with WithWaitState`
mixin WithWaitState implements ReduxAction<AppState> {
  // Wait starts here. Add the action itself (`this`) as a wait-flag reference.
  @override
  void before() => dispatch(WaitAction.add(this));

  // Wait ends here. Remove the action from the wait-flag references.
  @override
  void after() => dispatch(WaitAction.remove(this));
}

/// This action increments the counter by 1, and then gets some description
/// text relating to the new counter number. While it runs, it's in the
/// wait-flag set.
class IncrementAndGetDescriptionAction extends ReduxAction<AppState>
    with WithWaitState {
  @override
  Future<AppState> reduce() async {
    dispatch(IncrementAction(amount: 1));
    String description = await fetchNumberFact(state.counter);
    return state.copy(description: description);
  }
}

/// This action increments the counter by [amount].
class IncrementAction extends ReduxAction<AppState> {
  final int amount;

  IncrementAction({required this.amount});

  @override
  AppState reduce() => state.copy(counter: state.counter + amount);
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
        isWaiting: vm.isWaiting,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    description: state.description,

    /// While action `IncrementAndGetDescriptionAction` is running,
    /// [isWaiting] will be true.
    isWaiting: state.wait.isWaitingForType<IncrementAndGetDescriptionAction>(),

    onIncrement: () => dispatch(IncrementAndGetDescriptionAction()),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.description,
    required this.isWaiting,
    required this.onIncrement,
  }) : super(equals: [counter, description, isWaiting]);

  final int counter;
  final String description;
  final bool isWaiting;
  final VoidCallback onIncrement;
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({
    super.key,
    required this.counter,
    required this.description,
    required this.isWaiting,
    required this.onIncrement,
  });

  final int counter;
  final String description;
  final bool isWaiting;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(title: const Text('Wait Action Example')),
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
        ),
        if (isWaiting) ModalBarrier(color: Colors.red.withValues(alpha: 0.4)),
      ],
    );
  }
}
