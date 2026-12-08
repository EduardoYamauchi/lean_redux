import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class IncrementAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class SlowAction extends ReduxAction<int> {
  final Completer<void> gate = Completer<void>();

  @override
  Future<int> reduce() async {
    await gate.future;
    return state;
  }
}

class _Vm extends Vm {
  final int counter;

  _Vm(this.counter) : super(equals: [counter]);
}

class _Factory extends VmFactory<int, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(state);
}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key, this.rebuildOnChange = true});

  final bool rebuildOnChange;

  @override
  Widget build(BuildContext context) => StoreConnector<int, _Vm>(
    vm: _Factory.new,
    rebuildOnChange: rebuildOnChange,
    builder: (context, vm) =>
        Text('${vm.counter}', textDirection: TextDirection.ltr),
  );
}

/// The properties a node shows in the inspector, by name.
Map<String, DiagnosticsNode> propertiesOf(DiagnosticsNode node) => {
  for (final property in node.getProperties()) property.name!: property,
};

void main() {
  testWidgets('StoreProvider shows the state, the running actions and the '
      'counters', (tester) async {
    final store = Store<int>(initialState: 7);
    await tester.pumpWidget(
      StoreProvider<int>(store: store, child: const CounterConnector()),
    );

    final provider = tester.element(find.byType(StoreProvider<int>));
    var properties = propertiesOf(provider.toDiagnosticsNode());
    expect(properties['state']!.value, 7);
    expect(properties['actionsInProgress']!.toDescription(), 'none');
    expect(properties['dispatchCount']!.value, 0);
    expect(properties['reduceCount']!.value, 0);
    expect(properties['stateTimestamp']!.value, store.stateTimestamp);

    final slow = SlowAction();
    store.dispatch(slow);
    store.dispatch(IncrementAction());
    await tester.pumpAndSettle();

    properties = propertiesOf(provider.toDiagnosticsNode());
    expect(properties['state']!.value, 8);
    expect(properties['actionsInProgress']!.toDescription(), 'SlowAction');
    expect(properties['dispatchCount']!.value, 2);

    slow.gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a StoreConnector is one element, and its state shows the '
      'view-model', (tester) async {
    final store = Store<int>(initialState: 1);
    await tester.pumpWidget(
      StoreProvider<int>(store: store, child: const CounterConnector()),
    );

    expect(find.byType(StreamBuilder<_Vm>), findsNothing);
    final connector = tester.element(find.byType(StoreConnector<int, _Vm>));
    final textElement = tester.element(find.text('1'));
    var parent = textElement.debugGetCreatorChain(2);
    expect(parent, contains('StoreConnector<int, _Vm>'));

    final state = (connector as StatefulElement).state;
    var properties = propertiesOf(state.toDiagnosticsNode());
    expect(properties['vm']!.value, _Vm(1));
    expect(properties['vm.equals']!.value, [1]);
    expect(properties['error']!.value, isNull);

    store.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    properties = propertiesOf(state.toDiagnosticsNode());
    expect(properties['vm']!.value, _Vm(2));

    final widgetProperties = propertiesOf(connector.widget.toDiagnosticsNode());
    expect(widgetProperties['distinct']!.value, isNull);
    expect(widgetProperties['rebuildOnChange']!.value, isTrue);
  });

  testWidgets('a connector can stop and start following the store', (
    tester,
  ) async {
    final store = Store<int>(initialState: 1);
    await tester.pumpWidget(
      StoreProvider<int>(store: store, child: const CounterConnector()),
    );

    await tester.pumpWidget(
      StoreProvider<int>(
        store: store,
        child: const CounterConnector(rebuildOnChange: false),
      ),
    );
    store.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    await tester.pumpWidget(
      StoreProvider<int>(store: store, child: const CounterConnector()),
    );
    expect(find.text('2'), findsOneWidget);
    store.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('a connector follows the new store when the provider gets one', (
    tester,
  ) async {
    final first = Store<int>(initialState: 1);
    final second = Store<int>(initialState: 10);
    await tester.pumpWidget(
      StoreProvider<int>(store: first, child: const CounterConnector()),
    );
    await tester.pumpWidget(
      StoreProvider<int>(store: second, child: const CounterConnector()),
    );
    expect(find.text('10'), findsOneWidget);

    first.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    expect(find.text('10'), findsOneWidget);

    second.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    expect(find.text('11'), findsOneWidget);
  });

  testWidgets('an error in shouldUpdateModel shows as the connector error', (
    tester,
  ) async {
    final store = Store<int>(initialState: 1);
    await tester.pumpWidget(
      StoreProvider<int>(
        store: store,
        child: StoreConnector<int, int>(
          converter: (store) => store.state,
          shouldUpdateModel: (state) =>
              state < 2 ? true : throw StateError('invalid'),
          builder: (context, vm) =>
              Text('$vm', textDirection: TextDirection.ltr),
        ),
      ),
    );

    store.dispatch(IncrementAction());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isA<Error>());
  });
}
