import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  group('Store environment and props', () {
    test('env returns the environment passed to the constructor', () {
      final env = Object();
      final store = Store<int>(initialState: 0, environment: env);
      expect(store.env, same(env));
      expect(Store<int>(initialState: 0).env, isNull);
    });

    test(
      'prop returns the values passed in the constructor and in setProp',
      () {
        final store = Store<int>(initialState: 0, props: {'a': 1});
        expect(store.prop<int>('a'), 1);

        store.setProp('b', 'text');
        expect(store.prop<String>('b'), 'text');
        expect(store.prop<Object?>('missing'), isNull);
      },
    );

    test('disposeProps without a predicate closes Timer/Future/Stream related '
        'props and keeps the others', () async {
      final store = Store<int>(initialState: 0);

      var timerFired = false;
      final timer = Timer(const Duration(milliseconds: 20), () {
        timerFired = true;
      });

      final controller = StreamController<int>();
      final subscriptionSource = StreamController<int>();
      final subscription = subscriptionSource.stream.listen((_) {});
      final sink = _RecordingSink();

      store.setProp('timer', timer);
      store.setProp('future', Future<int>.error(StateError('ignored')));
      store.setProp('subscription', subscription);
      store.setProp('consumer', controller);
      store.setProp('sink', sink);
      store.setProp('plain', 42);

      store.disposeProps();

      expect(timer.isActive, isFalse);
      expect(controller.isClosed, isTrue);
      expect(sink.isClosed, isTrue);
      expect(store.props.keys, ['plain']);
      expect(store.prop<int>('plain'), 42);

      // The subscription was cancelled, so adding events does not reach it.
      // The timer never fires, and the ignored future error is not reported.
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(timerFired, isFalse);
      await subscriptionSource.close();
    });

    test('disposeProps with a predicate removes exactly the matching props, '
        'even if they are not Timer/Future/Stream related', () {
      final store = Store<int>(initialState: 0);
      final timer1 = Timer(const Duration(hours: 1), () {});
      final timer2 = Timer(const Duration(hours: 1), () {});
      store.setProp('timer1', timer1);
      store.setProp('timer2', timer2);
      store.setProp('number', 1);
      store.setProp('text', 'abc');

      store.disposeProps(
        ({Object? key, Object? value}) => key == 'timer1' || value is int,
      );

      expect(timer1.isActive, isFalse);
      expect(
        timer2.isActive,
        isTrue,
        reason: 'Props for which the predicate returns false are kept.',
      );
      expect(store.props.keys.toSet(), {'timer2', 'text'});
      timer2.cancel();
    });

    test('disposeProp closes and removes a single prop by key', () {
      final store = Store<int>(initialState: 0);
      final timer1 = Timer(const Duration(hours: 1), () {});
      final timer2 = Timer(const Duration(hours: 1), () {});
      store.setProp('timer1', timer1);
      store.setProp('timer2', timer2);
      store.setProp('plain', 'value');

      store.disposeProp('timer1');
      expect(timer1.isActive, isFalse);
      expect(timer2.isActive, isTrue);
      expect(store.props.keys.toSet(), {'timer2', 'plain'});

      // A non Timer/Future/Stream prop is also removed when named explicitly.
      store.disposeProp('plain');
      expect(store.props.keys.toSet(), {'timer2'});
      timer2.cancel();
    });
  });

  group('Store state timestamp, defineState and teardown', () {
    test('stateTimestamp is UTC and is updated when the state changes', () {
      final before = DateTime.now().toUtc();
      final store = Store<int>(initialState: 0);
      final initialTimestamp = store.stateTimestamp;
      expect(initialTimestamp.isUtc, isTrue);
      expect(initialTimestamp.isBefore(before), isFalse);

      store.dispatchSync(_IncrementAction());
      expect(store.state, 1);
      expect(store.stateTimestamp.isBefore(initialTimestamp), isFalse);
    });

    test('defineState changes the state and timestamp without notifying '
        'the onChange stream', () async {
      final store = Store<int>(initialState: 0);
      final emitted = <int>[];
      final subscription = store.onChange.listen(emitted.add);
      final timestampBefore = store.stateTimestamp;

      store.defineState(99);

      expect(store.state, 99);
      expect(store.stateTimestamp.isUtc, isTrue);
      expect(store.stateTimestamp.isBefore(timestampBefore), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isEmpty);
      await subscription.cancel();
    });

    test(
      'teardown sets the empty state and closes the onChange stream',
      () async {
        final store = Store<int>(initialState: 5);
        final done = Completer<void>();
        store.onChange.listen((_) {}, onDone: done.complete);

        await store.teardown(emptyState: 0);

        expect(store.state, 0);
        await done.future.timeout(const Duration(seconds: 1));
      },
    );

    test('teardown without an empty state keeps the current state', () async {
      final store = Store<int>(initialState: 5);
      await store.teardown();
      expect(store.state, 5);
    });
  });

  group('Store test info', () {
    test('onReduce is an empty stream when no testInfoPrinter or controller '
        'was set', () async {
      final store = Store<int>(initialState: 0);
      expect(await store.onReduce.isEmpty, isTrue);
    });

    test('a testInfoPrinter passed to the constructor receives INI and END '
        'info, and onReduce emits them too', () async {
      final printed = <TestInfo>[];
      final store = Store<int>(
        initialState: 0,
        testInfoPrinter: printed.add,
        syncStream: true,
      );
      expect(store.testInfoPrinter, isNotNull);

      final streamed = <TestInfo<int>>[];
      final subscription = store.onReduce.listen(streamed.add);

      store.dispatchSync(_IncrementAction());

      expect(printed.map((i) => i.ini), [true, false]);
      expect(printed.map((i) => i.state), [0, 1]);
      expect(printed.last.type, _IncrementAction);
      expect(streamed.map((i) => i.isINI), [true, false]);
      expect(streamed.last.isEND, isTrue);
      await subscription.cancel();
    });
  });

  group('Store with cloud sync', () {
    test(
      'saveInitialStateInCloud saves and remembers the initial state',
      () async {
        final cloud = _FakePersistor(throttle: null);
        final store = Store<int>(initialState: 0, cloudSync: cloud);

        await store.saveInitialStateInCloud(7);

        expect(cloud.calls, ['persistDifference(null -> 7)']);
        expect(store.getLastPersistedStateFromCloudSync(), 7);
      },
    );

    test('readStateFromCloudSync reads and remembers the state', () async {
      final cloud = _FakePersistor(throttle: null, storedState: 42);
      final store = Store<int>(initialState: 0, cloudSync: cloud);

      expect(await store.readStateFromCloudSync(), 42);
      expect(cloud.calls, ['readState']);
      expect(store.getLastPersistedStateFromCloudSync(), 42);
    });

    test(
      'deleteStateFromCloud deletes and forgets the last persisted state',
      () async {
        final cloud = _FakePersistor(throttle: null);
        final store = Store<int>(initialState: 3, cloudSync: cloud);
        expect(store.getLastPersistedStateFromCloudSync(), 3);

        await store.deleteStateFromCloud();

        expect(cloud.calls, ['deleteState']);
        expect(store.getLastPersistedStateFromCloudSync(), isNull);
      },
    );

    test('pauseCloudSync prevents new persistence processes until '
        'resumeCloudSync is called', () async {
      final cloud = _FakePersistor(throttle: null);
      final store = Store<int>(initialState: 0, cloudSync: cloud);

      store.pauseCloudSync();
      store.dispatchSync(_IncrementAction());
      expect(store.state, 1);
      expect(cloud.calls, isEmpty);

      store.resumeCloudSync();
      expect(cloud.calls, ['persistDifference(0 -> 1)']);

      await Future<void>.delayed(Duration.zero);
      expect(store.getLastPersistedStateFromCloudSync(), 1);
    });

    test('persistAndPauseCloudSync persists immediately (ignoring the '
        'throttle) and then pauses', () async {
      final cloud = _FakePersistor(throttle: const Duration(hours: 1));
      final store = Store<int>(initialState: 0, cloudSync: cloud);

      // The throttle period is not done, so the state is not persisted yet.
      store.dispatchSync(_IncrementAction());
      expect(cloud.calls, isEmpty);

      store.persistAndPauseCloudSync();
      expect(cloud.calls, ['persistDifference(0 -> 1)']);
      await Future<void>.delayed(Duration.zero);
      expect(store.getLastPersistedStateFromCloudSync(), 1);

      // Paused: new states are not persisted.
      store.dispatchSync(_IncrementAction());
      expect(store.state, 2);
      expect(cloud.calls, ['persistDifference(0 -> 1)']);
    });

    test(
      'cloud sync and local persistence are independent of each other',
      () async {
        final local = _FakePersistor(throttle: null);
        final cloud = _FakePersistor(throttle: null);
        final store = Store<int>(
          initialState: 0,
          persistor: local,
          cloudSync: cloud,
        );

        store.pauseCloudSync();
        store.dispatchSync(_IncrementAction());

        expect(local.calls, ['persistDifference(0 -> 1)']);
        expect(cloud.calls, isEmpty);
      },
    );
  });

  group('Store with local persistence', () {
    test('saveInitialStateInPersistence uses Persistor.saveInitialState, '
        'which by default persists the difference from a null state', () async {
      final local = _FakePersistor(throttle: null);
      final store = Store<int>(initialState: 0, persistor: local);

      await store.saveInitialStateInPersistence(10);

      expect(local.calls, ['persistDifference(null -> 10)']);
      expect(store.getLastPersistedStateFromPersistor(), 10);
    });

    test('without a persistor, the persistence methods do nothing', () async {
      final store = Store<int>(initialState: 0);
      await store.saveInitialStateInPersistence(1);
      await store.saveInitialStateInCloud(1);
      expect(await store.readStateFromPersistence(), isNull);
      expect(await store.readStateFromCloudSync(), isNull);
      expect(store.getLastPersistedStateFromPersistor(), isNull);
      expect(store.getLastPersistedStateFromCloudSync(), isNull);
    });
  });

  group('PersistorPrinterDecorator', () {
    test(
      'delegates every call to the decorated persistor and prints it',
      () async {
        final inner = _FakePersistor(
          throttle: const Duration(seconds: 5),
          storedState: 8,
        );
        final decorator = PersistorPrinterDecorator<int>(inner);
        final printed = <String>[];

        await runZoned(
          () async {
            expect(await decorator.readState(), 8);
            await decorator.deleteState();
            await decorator.persistDifference(
              lastPersistedState: 1,
              newState: 2,
            );
            await decorator.saveInitialState(3);
          },
          zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => printed.add(line),
          ),
        );

        expect(inner.calls, [
          'readState',
          'deleteState',
          'persistDifference(1 -> 2)',
          'persistDifference(null -> 3)',
        ]);
        expect(decorator.throttle, const Duration(seconds: 5));
        expect(printed, hasLength(4));
        expect(printed[0], 'Persistor: read state.');
        expect(printed[1], 'Persistor: delete state.');
        expect(printed[2], startsWith('Persistor: persist difference:\n'));
        expect(printed[2], contains('lastPersistedState = 1'));
        expect(printed[3], 'Persistor: save initial state.');
      },
    );

    test('persistDifference prints the value of the new state', () async {
      final decorator = PersistorPrinterDecorator<int>(
        _FakePersistor(throttle: null),
      );
      final printed = <String>[];

      await runZoned(
        () => decorator.persistDifference(lastPersistedState: 1, newState: 2),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      );

      expect(printed.single, contains('newState = 2'));
    });
  });

  group('PersistorDummy and PersistException', () {
    test('PersistorDummy does nothing and has no throttle', () async {
      final dummy = PersistorDummy<int>();
      expect(await dummy.readState(), isNull);
      await dummy.deleteState();
      await dummy.persistDifference(lastPersistedState: 1, newState: 2);
      await dummy.saveInitialState(3);
      expect(dummy.throttle, isNull);

      // A store using it keeps working normally.
      final store = Store<int?>(initialState: 0, persistor: dummy);
      await store.dispatchAndWait(UpdateStateAction<int?>(5));
      expect(store.state, 5);
    });

    test('PersistException equality and hashCode depend on the error', () {
      final a = PersistException('disk full');
      final b = PersistException('disk full');
      final c = PersistException('other');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect({a, b, c}, hasLength(2));
      expect(a.toString(), 'disk full');
    });
  });
}

class _IncrementAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class _RecordingSink implements Sink<int> {
  bool isClosed = false;

  @override
  void add(int data) {}

  @override
  void close() => isClosed = true;
}

class _FakePersistor extends Persistor<int> {
  _FakePersistor({required Duration? throttle, this.storedState})
    : _throttle = throttle;

  final Duration? _throttle;
  final int? storedState;
  final List<String> calls = [];

  @override
  Future<int?> readState() async {
    calls.add('readState');
    return storedState;
  }

  @override
  Future<void> deleteState() async {
    calls.add('deleteState');
  }

  @override
  Future<void> persistDifference({
    required int? lastPersistedState,
    required int newState,
  }) async {
    calls.add('persistDifference($lastPersistedState -> $newState)');
  }

  @override
  Duration? get throttle => _throttle;
}
