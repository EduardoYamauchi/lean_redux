// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

late Store<AppState> store;

/// This example shows a counter and three buttons.
/// Each button dispatches an async action, and shows a spinner (and is
/// disabled) while its action is running. The view-model reads this with
/// `isWaiting(ActionType)`.
///
/// - The "+" button waits 2 seconds, then increments the counter.
/// - The "Fail with dialog" button waits 2 seconds, then fails, showing a dialog.
/// - The "Fail no dialog" button waits 2 seconds, then fails, with no dialog.
void main() {
  store = Store<AppState>(
    initialState: const AppState(counter: 0, something: 0),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: MaterialApp(
      home: UserExceptionDialog<AppState>(child: const HomePage()),
    ),
  );
}

/// The page layout. It doesn't touch the store: it only places the connectors.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Spinner With StoreConnector')),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('You have pushed the button this many times:'),
            CounterConnector(),
          ],
        ),
      ),
      // Each button is disabled, and shows a spinner, while its action is running.
      floatingActionButton: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpinnerButtonConnector(
            actionType: FailWithDialogAction,
            createAction: FailWithDialogAction.new,
            child: Text('Fail with dialog', textAlign: TextAlign.center),
          ),
          SizedBox(width: 12),
          SpinnerButtonConnector(
            actionType: FailNoDialogAction,
            createAction: FailNoDialogAction.new,
            child: Text('Fail no dialog', textAlign: TextAlign.center),
          ),
          SizedBox(width: 12),
          SpinnerButtonConnector(
            actionType: WaitAndIncrementAction,
            createAction: WaitAndIncrementAction.new,
            child: Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

/// This connector shows the counter.
class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _CounterVm>(
      vm: _CounterFactory.new,
      builder: (BuildContext context, _CounterVm vm) =>
          CounterText(counter: vm.counter),
    );
  }
}

class _CounterFactory
    extends VmFactory<AppState, CounterConnector, _CounterVm> {
  @override
  _CounterVm fromStore() => _CounterVm(counter: state.counter);
}

class _CounterVm extends Vm {
  _CounterVm({required this.counter}) : super(equals: [counter]);

  final int counter;
}

/// This connector shows a button that dispatches the action created by
/// [createAction], and shows a spinner while an action of type [actionType]
/// is running.
class SpinnerButtonConnector extends StatelessWidget {
  const SpinnerButtonConnector({
    super.key,
    required this.actionType,
    required this.createAction,
    required this.child,
  });

  final Type actionType;
  final ReduxAction<AppState> Function() createAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _SpinnerButtonVm>(
      // This factory needs the connector fields, so it gets `this`.
      vm: () => _SpinnerButtonFactory(this),
      builder: (BuildContext context, _SpinnerButtonVm vm) => SpinnerButton(
        isWaiting: vm.isWaiting,
        onPressed: vm.onPressed,
        child: child,
      ),
    );
  }
}

class _SpinnerButtonFactory
    extends VmFactory<AppState, SpinnerButtonConnector, _SpinnerButtonVm> {
  _SpinnerButtonFactory(super.connector);

  @override
  _SpinnerButtonVm fromStore() => _SpinnerButtonVm(
    isWaiting: isWaiting(connector.actionType),
    onPressed: () => dispatch(connector.createAction()),
  );
}

class _SpinnerButtonVm extends Vm {
  _SpinnerButtonVm({required this.isWaiting, required this.onPressed})
    : super(equals: [isWaiting]);

  final bool isWaiting;
  final VoidCallback onPressed;
}

/// This action waits for 2 seconds, then increments the counter by 1.
class WaitAndIncrementAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    await Future.delayed(const Duration(seconds: 2));
    return AppState(counter: state.counter + 1, something: state.something);
  }
}

/// This action waits for 2 seconds, then fails with a dialog.
class FailWithDialogAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    await Future.delayed(const Duration(seconds: 2));
    throw const UserException('The increment failed!');
  }
}

/// This action waits for 2 seconds, then fails with no dialog.
class FailNoDialogAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    await Future.delayed(const Duration(seconds: 2));
    throw const UserException('The increment failed!').noDialog;
  }
}

/// Dumb-widget that shows the counter.
class CounterText extends StatelessWidget {
  const CounterText({super.key, required this.counter});

  final int counter;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$counter',
      style: const TextStyle(fontSize: 40, color: Colors.black),
    );
  }
}

/// Dumb-widget that shows a button, or a disabled spinner while [isWaiting].
class SpinnerButton extends StatelessWidget {
  const SpinnerButton({
    super.key,
    required this.isWaiting,
    required this.onPressed,
    required this.child,
  });

  final bool isWaiting;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return isWaiting
        ? const FloatingActionButton(
            disabledElevation: 0,
            onPressed: null,
            child: SizedBox(
              width: 25,
              height: 25,
              child: CircularProgressIndicator(),
            ),
          )
        : FloatingActionButton(
            disabledElevation: 0,
            onPressed: onPressed,
            child: child,
          );
  }
}

@immutable
class AppState {
  final int counter;
  final int something;

  const AppState({required this.counter, required this.something});

  @override
  String toString() => 'AppState{counter: $counter}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          counter == other.counter;

  @override
  int get hashCode => counter.hashCode;
}
