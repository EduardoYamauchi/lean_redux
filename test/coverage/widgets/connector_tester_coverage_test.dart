import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
// ConnectorTester is not exported by the package library.
import 'package:lean_redux/src/connector_tester.dart';

class SetValueAction extends ReduxAction<int> {
  final int value;

  SetValueAction(this.value);

  @override
  int reduce() => value;
}

/// A connector that dispatches actions from its callbacks.
class CallbacksConnector extends StatelessWidget {
  final List<String> log;

  const CallbacksConnector(this.log);

  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
    converter: (store) => store.state,
    onInit: (store) => store.dispatch(SetValueAction(10)),
    onDispose: (store) => store.dispatch(SetValueAction(-1)),
    onWillChange: (context, store, previousVm, newVm) {
      log.add(
        'willChange:$previousVm->$newVm '
        'context:${context.runtimeType} '
        'state:${store.state}',
      );
    },
    builder: (context, vm) => Text('$vm'),
  );
}

/// A connector without any callbacks.
class PlainConnector extends StatelessWidget {
  const PlainConnector();

  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
    converter: (store) => store.state,
    builder: (context, vm) => Text('$vm'),
  );
}

void main() {
  test('storeConnector is the StoreConnector built by the widget, cached', () {
    final store = Store<int>(initialState: 0);
    final tester = ConnectorTester<int, int>(
      store,
      const CallbacksConnector([]),
    );

    final connector = tester.storeConnector;

    expect(connector, isA<StoreConnector<int, int>>());
    expect(connector.onInit, isNotNull);
    expect(tester.storeConnector, same(connector));
  });

  test('runOnInit runs the onInit callback with the store', () {
    final store = Store<int>(initialState: 0);

    ConnectorTester<int, int>(store, const CallbacksConnector([])).runOnInit();

    expect(store.state, 10);
  });

  test('runOnDispose runs the onDispose callback with the store', () {
    final store = Store<int>(initialState: 0);

    ConnectorTester<int, int>(
      store,
      const CallbacksConnector([]),
    ).runOnDispose();

    expect(store.state, -1);
  });

  test('runOnWillChange runs the onWillChange callback with both models', () {
    final store = Store<int>(initialState: 5);
    final log = <String>[];

    ConnectorTester<int, int>(
      store,
      CallbacksConnector(log),
    ).runOnWillChange(1, 2);

    expect(log, ['willChange:1->2 context:StatelessElement state:5']);
  });

  test('the run methods do nothing when the callbacks are not defined', () {
    final store = Store<int>(initialState: 3);
    final tester = ConnectorTester<int, int>(store, const PlainConnector());

    tester.runOnInit();
    tester.runOnDispose();
    tester.runOnWillChange(1, 2);

    expect(store.state, 3);
    expect(store.dispatchCount, 0);
  });
}
