import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class SetValueAction extends ReduxAction<int> {
  final int value;

  SetValueAction(this.value);

  @override
  int reduce() => value;
}

/// A sync action that does not change the state.
class KeepStateAction extends ReduxAction<int> {
  @override
  int? reduce() => null;
}

/// An async action that finishes only when [completer] completes.
class SlowAction extends ReduxAction<int> {
  final Completer<void> completer;

  SlowAction(this.completer);

  @override
  Future<int?> reduce() async {
    await completer.future;
    return null;
  }
}

class ValueVm extends Vm {
  final int value;

  ValueVm(this.value) : super(equals: [value]);
}

class ValueFactory extends VmFactory<int, Widget, ValueVm> {
  @override
  ValueVm fromStore() => ValueVm(state);
}

class WaitingVm extends Vm {
  final bool waiting;

  WaitingVm(this.waiting) : super(equals: [waiting]);
}

class WaitingFactory extends VmFactory<int, Widget, WaitingVm> {
  @override
  WaitingVm fromStore() => WaitingVm(isWaiting(SlowAction));
}

/// Passed as the `debug` parameter, so its type shows up in error messages.
class DebugMarker {}

/// A connector whose `vm` and `converter` getters both return null.
class ConnectorWithoutModelSource extends StoreConnector<int, int> {
  ConnectorWithoutModelSource()
    : super(converter: _identity, builder: _buildText);

  static int _identity(Store<int> store) => store.state;

  static Widget _buildText(BuildContext context, int vm) => Text('$vm');

  @override
  StoreConverter<int, int>? get converter => null;
}

class RecordingModelObserver implements ModelObserver<Object?> {
  final List<(Object?, Object?, bool?)> calls = [];

  @override
  void observe({
    required Object? modelPrevious,
    required Object? modelCurrent,
    bool? isDistinct,
    StoreConnectorInterface? storeConnector,
    int? reduceCount,
    int? dispatchCount,
  }) {
    calls.add((modelPrevious, modelCurrent, isDistinct));
  }
}

class ThrowingModelObserver implements ModelObserver<Object?> {
  @override
  void observe({
    required Object? modelPrevious,
    required Object? modelCurrent,
    bool? isDistinct,
    StoreConnectorInterface? storeConnector,
    int? reduceCount,
    int? dispatchCount,
  }) {
    throw StateError('observer failed');
  }
}

Widget wrap(Store<int> store, Widget child) => StoreProvider<int>(
  store: store,
  child: Directionality(textDirection: TextDirection.ltr, child: child),
);

void main() {
  group('StoreConnector.getLatestModel', () {
    test('creates the model with the vm factory, using the store state', () {
      final store = Store<int>(initialState: 42);
      final connector = StoreConnector<int, ValueVm>(
        vm: () => ValueFactory(),
        builder: (context, vm) => Text('${vm.value}'),
      );

      final model = connector.getLatestModel(store);

      expect(model, isA<ValueVm>());
      expect(model.value, 42);
    });

    test('creates the model with the converter', () {
      final store = Store<int>(initialState: 7);
      final connector = StoreConnector<int, String>(
        converter: (store) => 'value ${store.state}',
        builder: (context, vm) => Text(vm),
      );

      expect(connector.getLatestModel(store), 'value 7');
    });

    test('throws an AssertionError when there is no vm and no converter', () {
      final store = Store<int>(initialState: 7);
      final connector = ConnectorWithoutModelSource();

      expect(
        () => connector.getLatestModel(store),
        throwsA(
          isA<AssertionError>().having(
            (e) => e.message.toString(),
            'message',
            contains("View-model can't be created"),
          ),
        ),
      );
    });
  });

  group('StoreConnector lifecycle callbacks', () {
    testWidgets('onInit runs before the first model is created', (
      tester,
    ) async {
      final store = Store<int>(initialState: 0);
      Store<int>? initStore;

      await tester.pumpWidget(
        wrap(
          store,
          StoreConnector<int, int>(
            converter: (store) => store.state,
            onInit: (store) {
              initStore = store;
              store.dispatch(SetValueAction(7));
            },
            builder: (context, vm) => Text('$vm'),
          ),
        ),
      );

      expect(initStore, same(store));
      expect(find.text('7'), findsOneWidget);
    });

    testWidgets('onDispose runs when the connector leaves the tree', (
      tester,
    ) async {
      final store = Store<int>(initialState: 0);
      final disposed = <Store<int>>[];

      await tester.pumpWidget(
        wrap(
          store,
          StoreConnector<int, int>(
            converter: (store) => store.state,
            onDispose: disposed.add,
            builder: (context, vm) => Text('$vm'),
          ),
        ),
      );
      expect(disposed, isEmpty);

      await tester.pumpWidget(wrap(store, const SizedBox()));

      expect(disposed, [same(store)]);
    });

    testWidgets(
      'onInitialBuild runs once, after the first frame, with the initial model',
      (tester) async {
        final store = Store<int>(initialState: 3);
        final calls = <(BuildContext?, Store<int>, int)>[];
        final log = <String>[];

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              converter: (store) => store.state,
              onInitialBuild: (context, store, vm) {
                log.add('initialBuild:$vm');
                calls.add((context, store, vm));
              },
              builder: (context, vm) {
                log.add('build:$vm');
                return Text('$vm');
              },
            ),
          ),
        );

        expect(log, ['build:3', 'initialBuild:3']);
        expect(calls.single.$1, isNotNull);
        expect(calls.single.$2, same(store));

        store.dispatch(SetValueAction(4));
        await tester.pumpAndSettle();

        expect(log, ['build:3', 'initialBuild:3', 'build:4']);
      },
    );

    testWidgets(
      'onWillChange runs before the build and onDidChange runs after it',
      (tester) async {
        final store = Store<int>(initialState: 0);
        final log = <String>[];
        final contexts = <BuildContext?>[];

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              converter: (store) => store.state,
              onWillChange: (context, store, previousVm, newVm) {
                contexts.add(context);
                log.add('willChange:$previousVm->$newVm');
              },
              onDidChange: (context, store, vm) {
                contexts.add(context);
                log.add('didChange:$vm');
              },
              builder: (context, vm) {
                log.add('build:$vm');
                return Text('$vm');
              },
            ),
          ),
        );
        expect(log, ['build:0']);

        store.dispatch(SetValueAction(1));
        await tester.pumpAndSettle();

        expect(log, ['build:0', 'willChange:0->1', 'build:1', 'didChange:1']);
        expect(contexts, everyElement(isNotNull));
        expect(find.text('1'), findsOneWidget);
      },
    );
  });

  group('StoreConnector store replacement', () {
    testWidgets('a connector follows the store when the provider changes it', (
      tester,
    ) async {
      final store1 = Store<int>(initialState: 1);
      final store2 = Store<int>(initialState: 2);
      var builds = 0;

      // The same widget instance is used in every pump, so the connector is
      // only rebuilt when the provider notifies it.
      final connector = StoreConnector<int, int>(
        converter: (store) => store.state,
        builder: (context, vm) {
          builds++;
          return Text('$vm');
        },
      );

      await tester.pumpWidget(wrap(store1, connector));
      expect(find.text('1'), findsOneWidget);
      expect(builds, 1);

      await tester.pumpWidget(wrap(store2, connector));
      expect(find.text('2'), findsOneWidget);
      expect(builds, 2);

      // Providing the same store again does not notify the connector.
      await tester.pumpWidget(wrap(store2, connector));
      expect(builds, 2);

      // The connector now listens to the new store only.
      store1.dispatch(SetValueAction(10));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);

      store2.dispatch(SetValueAction(20));
      await tester.pumpAndSettle();
      expect(find.text('20'), findsOneWidget);
    });
  });

  group('StoreConnector errors while creating the model', () {
    testWidgets(
      'a converter that throws on the first build reports the error with the debug type',
      (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              debug: DebugMarker(),
              converter: (store) => throw StateError('boom'),
              builder: (context, vm) => Text('$vm'),
            ),
          ),
        );

        final error = tester.takeException();
        expect(error, isA<Error>());
        expect(
          error.toString(),
          startsWith(
            'Error creating the view model (DebugMarker): '
            'Bad state: boom',
          ),
        );
      },
    );

    testWidgets(
      'with rebuildOnChange false, a converter error is reported without the debug type',
      (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              rebuildOnChange: false,
              converter: (store) => throw StateError('boom'),
              builder: (context, vm) => Text('$vm'),
            ),
          ),
        );

        expect(
          tester.takeException().toString(),
          startsWith('Error creating the view model: Bad state: boom'),
        );
      },
    );

    testWidgets(
      'with rebuildOnChange false, the widget builds once and ignores state changes',
      (tester) async {
        final store = Store<int>(initialState: 5);
        var builds = 0;

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              rebuildOnChange: false,
              converter: (store) => store.state,
              builder: (context, vm) {
                builds++;
                return Text('$vm');
              },
            ),
          ),
        );
        expect(find.text('5'), findsOneWidget);

        store.dispatch(SetValueAction(6));
        await tester.pumpAndSettle();

        expect(find.text('5'), findsOneWidget);
        expect(builds, 1);
      },
    );

    testWidgets(
      'a converter that throws after a state change reports the error, '
      'and the widget recovers on the next valid state',
      (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              converter: (store) {
                if (store.state == 13) throw StateError('unlucky');
                return store.state;
              },
              builder: (context, vm) => Text('$vm'),
            ),
          ),
        );
        expect(find.text('0'), findsOneWidget);

        store.dispatch(SetValueAction(13));
        await tester.pumpAndSettle();

        expect(
          tester.takeException().toString(),
          startsWith('Error creating the view model: Bad state: unlucky'),
        );

        store.dispatch(SetValueAction(14));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('14'), findsOneWidget);
      },
    );

    testWidgets(
      'a connector without vm and converter reports an AssertionError when built',
      (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(wrap(store, ConnectorWithoutModelSource()));

        expect(
          tester.takeException().toString(),
          contains(
            "View-model can't be created. "
            'Please provide vm or converter parameter.',
          ),
        );
      },
    );
  });

  group('StoreConnector distinct and the ModelObserver', () {
    testWidgets(
      'with distinct false, the widget rebuilds even if the model is equal, '
      'and the observer is told the model is not distinct',
      (tester) async {
        final observer = RecordingModelObserver();
        final store = Store<int>(initialState: 0, modelObserver: observer);
        var builds = 0;

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              distinct: false,
              converter: (store) => store.state,
              builder: (context, vm) {
                builds++;
                return Text('$vm');
              },
            ),
          ),
        );
        expect(builds, 1);

        store.dispatch(SetValueAction(5));
        await tester.pumpAndSettle();
        expect(find.text('5'), findsOneWidget);
        expect(builds, 2);
        expect(observer.calls.last, (0, 5, false));

        store.dispatch(KeepStateAction());
        await tester.pumpAndSettle();
        expect(builds, 3);
        expect(observer.calls.last, (5, 5, false));
      },
    );

    testWidgets(
      'with distinct true, an equal model does not rebuild the widget',
      (tester) async {
        final observer = RecordingModelObserver();
        final store = Store<int>(initialState: 0, modelObserver: observer);
        var builds = 0;

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              distinct: true,
              converter: (store) => store.state,
              builder: (context, vm) {
                builds++;
                return Text('$vm');
              },
            ),
          ),
        );

        store.dispatch(SetValueAction(5));
        await tester.pumpAndSettle();
        expect(builds, 2);
        expect(observer.calls.last, (0, 5, true));

        store.dispatch(KeepStateAction());
        await tester.pumpAndSettle();
        expect(builds, 2);
        expect(observer.calls.last, (5, 5, false));
      },
    );

    testWidgets('an observer that throws does not break the widget, '
        'and its error is thrown asynchronously', (tester) async {
      final store = Store<int>(
        initialState: 0,
        modelObserver: ThrowingModelObserver(),
      );
      final errors = <Object>[];

      // The connector subscribes to the store inside this zone, so the error
      // thrown asynchronously by the connector reaches its error handler.
      await runZonedGuarded(
        () => tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              converter: (store) => store.state,
              builder: (context, vm) => Text('$vm'),
            ),
          ),
        ),
        (error, stackTrace) => errors.add(error),
      );
      expect(find.text('0'), findsOneWidget);

      store.dispatch(SetValueAction(1));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1));

      expect(find.text('1'), findsOneWidget);
      expect(errors, hasLength(1));
      expect(
        errors.single.toString(),
        "Method 'ModelObserver.observe()' has thrown an error:\n"
        '  Bad state: observer failed',
      );
    });
  });

  group('StoreConnector.shouldUpdateModel', () {
    testWidgets('with vm, invalid states are ignored', (tester) async {
      final store = Store<int>(initialState: 0);
      var builds = 0;

      await tester.pumpWidget(
        wrap(
          store,
          StoreConnector<int, ValueVm>(
            vm: () => ValueFactory(),
            shouldUpdateModel: (state) => state < 100,
            builder: (context, vm) {
              builds++;
              return Text('${vm.value}');
            },
          ),
        ),
      );
      expect(find.text('0'), findsOneWidget);

      store.dispatch(SetValueAction(200));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
      expect(builds, 1);

      store.dispatch(SetValueAction(5));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets(
      'with vm, when a valid state is followed by an invalid one before the '
      'widget rebuilds, the model uses the last valid state',
      (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, ValueVm>(
              vm: () => ValueFactory(),
              shouldUpdateModel: (state) => state < 100,
              builder: (context, vm) => Text('${vm.value}'),
            ),
          ),
        );

        store.dispatch(SetValueAction(5));
        // Lets the store notify the connector, without rebuilding the widget.
        await Future<void>.value();
        store.dispatch(SetValueAction(200));
        await tester.pumpAndSettle();

        expect(store.state, 200);
        expect(find.text('5'), findsOneWidget);
      },
    );

    testWidgets(
      'with vm, when another listener changes the state to an invalid one '
      'before the connector is notified, the model uses the notified state',
      (tester) async {
        final store = Store<int>(initialState: 0);
        // Subscribed before the connector, so it runs first.
        store.onChange.listen((state) {
          if (state == 5) store.dispatch(SetValueAction(200));
        });

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, ValueVm>(
              vm: () => ValueFactory(),
              shouldUpdateModel: (state) => state < 100,
              builder: (context, vm) => Text('${vm.value}'),
            ),
          ),
        );

        store.dispatch(SetValueAction(5));
        await tester.pumpAndSettle();

        expect(store.state, 200);
        expect(find.text('5'), findsOneWidget);
      },
    );

    testWidgets(
      'with vm, changes in the same microtask reach the connector as one '
      'notification, with the latest state',
      (tester) async {
        final store = Store<int>(initialState: 0);
        final notified = <int>[];
        store.onChange.listen(notified.add);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, ValueVm>(
              vm: () => ValueFactory(),
              shouldUpdateModel: (state) => state < 100,
              builder: (context, vm) => Text('${vm.value}'),
            ),
          ),
        );

        // The valid state 5 is never notified: the connector only gets 200.
        store.dispatch(SetValueAction(5));
        store.dispatch(SetValueAction(200));
        await tester.pumpAndSettle();

        expect(store.state, 200);
        expect(notified, [200]);
        expect(find.text('0'), findsOneWidget);
      },
    );

    group('with converter', () {
      testWidgets('invalid states are ignored', (tester) async {
        final store = Store<int>(initialState: 0);

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, int>(
              converter: (store) => store.state,
              shouldUpdateModel: (state) => state < 100,
              builder: (context, vm) => Text('$vm'),
            ),
          ),
        );

        store.dispatch(SetValueAction(200));
        await tester.pumpAndSettle();

        expect(find.text('0'), findsOneWidget);
      });
    });

    testWidgets(
      'with shouldUpdateModel, the widget rebuilds when the actions in '
      'progress change, even if the state is the same',
      (tester) async {
        final store = Store<int>(initialState: 0);
        final completer = Completer<void>();
        var builds = 0;

        await tester.pumpWidget(
          wrap(
            store,
            StoreConnector<int, WaitingVm>(
              vm: () => WaitingFactory(),
              shouldUpdateModel: (state) => true,
              builder: (context, vm) {
                builds++;
                return Text(vm.waiting ? 'waiting' : 'idle');
              },
            ),
          ),
        );
        expect(find.text('idle'), findsOneWidget);

        store.dispatch(SlowAction(completer));
        await tester.pumpAndSettle();
        expect(find.text('waiting'), findsOneWidget);
        expect(builds, 2);

        completer.complete();
        await tester.pumpAndSettle();
        expect(find.text('idle'), findsOneWidget);
        expect(builds, 3);

        // Same state and same actions in progress: no rebuild.
        store.dispatch(KeepStateAction());
        await tester.pumpAndSettle();
        expect(builds, 3);
      },
    );
  });
}
