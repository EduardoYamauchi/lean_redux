// The lrstate, lraction, lrasync, lrfactory and lrvm snippets from
// snippets/lean_redux.code-snippets, expanded with their default values.
// test/snippets_test.dart keeps each region in sync with its snippet, and the
// analyzer checks that they compile together.
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

// snippet:start lrstate
@immutable
class AppState {
  const AppState({this.counter = 0});

  final int counter;

  AppState copy({int? counter}) => AppState(counter: counter ?? this.counter);
}
// snippet:end

// snippet:start lraction
class IncrementAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => state.copy(counter: state.counter + 1);
}
// snippet:end

// snippet:start lrasync
class LoadAction extends ReduxAction<AppState> {
  @override
  Future<AppState?> reduce() async {
    // Call your API here.
    return state;
  }
}
// snippet:end

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => Text('${vm.counter}'),
  );
}

// snippet:start lrfactory
class _Factory extends VmFactory<AppState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    isLoading: isWaiting(LoadAction),
    error: exceptionFor(LoadAction)?.message,
    onIncrement: () => dispatch(IncrementAction()),
  );
}
// snippet:end

// snippet:start lrvm
class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
  }) : super(equals: [counter, isLoading, error]);

  final int counter;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;
}

// snippet:end
