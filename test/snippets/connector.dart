// The lrconnector snippet from snippets/lean_redux.code-snippets, expanded
// with its default values. test/snippets_test.dart keeps the region in sync
// with the snippet, and the analyzer checks that it compiles.
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

import 'app.dart' show AppState;

// snippet:start lrconnector
class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => CounterWidget(counter: vm.counter),
  );
}

class _Factory extends VmFactory<AppState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(counter: state.counter);
}

class _Vm extends Vm {
  _Vm({required this.counter}) : super(equals: [counter]);

  final int counter;
}

class CounterWidget extends StatelessWidget {
  const CounterWidget({super.key, required this.counter});

  final int counter;

  @override
  Widget build(BuildContext context) => Text('$counter');
}

// snippet:end
