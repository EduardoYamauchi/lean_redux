import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  group('onChange', () {
    test(
      'changes in the same microtask emit once, with the latest state',
      () async {
        final store = Store<int>(initialState: 0);
        final notified = <int>[];
        store.onChange.listen(notified.add);

        store.dispatch(_SetAction(1));
        store.dispatch(_SetAction(2));
        store.dispatch(_SetAction(3));
        expect(notified, isEmpty);

        await Future<void>.value();
        expect(notified, [3]);

        store.dispatch(_SetAction(4));
        await Future<void>.value();
        expect(notified, [3, 4]);
      },
    );

    test('with syncStream, every change emits right away', () {
      final store = Store<int>(initialState: 0, syncStream: true);
      final notified = <int>[];
      store.onChange.listen(notified.add);

      store.dispatch(_SetAction(1));
      store.dispatch(_SetAction(2));

      expect(notified, [1, 2]);
    });

    test('notify: false does not emit', () async {
      final store = Store<int>(initialState: 0);
      final notified = <int>[];
      store.onChange.listen(notified.add);

      store.dispatch(_SetAction(1), notify: false);
      await Future<void>.value();

      expect(store.state, 1);
      expect(notified, isEmpty);
    });

    test('teardown delivers a notification that is still waiting', () async {
      final store = Store<int>(initialState: 0);
      final notified = <int>[];
      final done = Completer<void>();
      store.onChange.listen(notified.add, onDone: done.complete);

      store.dispatch(_SetAction(1));
      await store.teardown();
      await done.future;

      expect(notified, [1]);
    });

    test('a listener that dispatches gets the next state later', () async {
      final store = Store<int>(initialState: 0);
      final notified = <int>[];
      store.onChange.listen((state) {
        notified.add(state);
        if (state == 1) store.dispatch(_SetAction(2));
      });

      store.dispatch(_SetAction(1));
      await Future<void>.value();
      await Future<void>.value();

      expect(notified, [1, 2]);
    });
  });

  group('stateTimestamp', () {
    test('changes in the same microtask share one timestamp', () async {
      final store = Store<int>(initialState: 0);
      final before = store.stateTimestamp;

      await Future<void>.delayed(const Duration(milliseconds: 2));
      store.dispatch(_SetAction(1));
      final first = store.stateTimestamp;
      store.dispatch(_SetAction(2));

      expect(first.isAfter(before), isTrue);
      expect(first.isUtc, isTrue);
      expect(store.stateTimestamp, first);

      await Future<void>.delayed(const Duration(milliseconds: 2));
      store.dispatch(_SetAction(3));
      expect(store.stateTimestamp.isAfter(first), isTrue);
    });
  });

  group('async actions', () {
    test(
      'a reduce that throws before returning its future fails the action',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _ThrowsSyncFutureAction();

        await expectLater(
          store.dispatchAndWait(action),
          throwsA(isA<StateError>()),
        );
        expect(action.status.isCompletedFailed, isTrue);
        expect(action.status.hasFinishedMethodBefore, isTrue);
        expect(action.status.hasFinishedMethodReduce, isFalse);
        expect(store.state, 0);
      },
    );

    test('an error while registering the new state fails the action', () async {
      final store = Store<int>(
        initialState: 0,
        stateObservers: [_ThrowingStateObserver()],
      );
      final action = _AsyncAddAction();

      await expectLater(
        store.dispatchAndWait(action),
        throwsA(isA<StateError>()),
      );
      expect(action.status.isCompletedFailed, isTrue);
      expect(action.status.hasFinishedMethodReduce, isFalse);
      expect(store.state, 1);
    });
  });

  group('actionsInProgress', () {
    test('behaves like an identity set while actions run', () async {
      final store = Store<int>(initialState: 0);
      final other = Store<int>(initialState: 0);
      final a = _SlowAction();
      final b = _SlowAction();
      final c = _SlowAction();

      store.dispatch(a);
      store.dispatch(b);
      store.dispatch(c);

      final running = store.actionsInProgress();
      expect(running, hasLength(3));
      expect(running, isNotEmpty);
      expect(running.contains(b), isTrue);
      // ignore: collection_methods_unrelated_type
      expect(running.contains('not an action'), isFalse);
      expect(other.actionsInProgress().contains(b), isFalse);
      expect(running.lookup(b), same(b));
      expect(running.lookup(_SlowAction()), isNull);
      expect(running.toSet(), {a, b, c});

      // Finishing the action in the middle keeps the others.
      b.finish();
      await Future<void>.value();
      expect(store.actionsInProgress(), {a, c});

      c.finish();
      a.finish();
      await Future<void>.value();
      expect(store.actionsInProgress(), isEmpty);
      expect(store.actionsInProgress().isEmpty, isTrue);
    });

    test('grows past its first buffer and keeps every action', () async {
      final store = Store<int>(initialState: 0);
      final actions = List.generate(20, (_) => _SlowAction());
      actions.forEach(store.dispatch);

      expect(store.actionsInProgress(), hasLength(20));
      expect(store.actionsInProgress().toSet(), actions.toSet());
      expect(actions.every(store.isWaiting), isTrue);

      for (final action in actions.reversed) {
        action.finish();
      }
      await Future<void>.value();
      expect(store.actionsInProgress(), isEmpty);
      expect(store.state, 20);
    });
  });
}

class _SetAction extends ReduxAction<int> {
  _SetAction(this.value);

  final int value;

  @override
  int reduce() => value;
}

class _ThrowsSyncFutureAction extends ReduxAction<int> {
  @override
  Future<int> reduce() => throw StateError('reduce');
}

class _AsyncAddAction extends ReduxAction<int> {
  @override
  Future<int> reduce() async {
    await Future<void>.value();
    return state + 1;
  }
}

class _ThrowingStateObserver extends StateObserver<int> {
  @override
  void observe(
    ReduxAction<int> action,
    int prevState,
    int newState,
    Object? error,
    int dispatchCount,
  ) {
    if (error == null) throw StateError('observer');
  }
}

class _SlowAction extends ReduxAction<int> {
  final _done = Completer<void>();

  void finish() => _done.complete();

  @override
  Future<int> reduce() async {
    await _done.future;
    return state + 1;
  }
}
