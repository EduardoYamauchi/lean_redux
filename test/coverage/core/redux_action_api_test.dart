import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  group('ReduxAction store accessors', () {
    test('env, prop and setProp read and write the store values', () async {
      final env = {'service': 'locator'};
      final store = Store<int>(
        initialState: 0,
        environment: env,
        props: {'initial': 1},
      );
      final action = _RecorderAction();

      await store.dispatchAndWait(action);

      expect(action.seenEnv, same(env));
      expect(action.seenProp, 1);
      expect(store.prop<String>('setByAction'), 'value');
    });

    test('disposeProps and disposeProp dispose the store props', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);
      final timer1 = Timer(const Duration(hours: 1), () {});
      final timer2 = Timer(const Duration(hours: 1), () {});
      final timer3 = Timer(const Duration(hours: 1), () {});

      store.setProp('timer1', timer1);
      store.setProp('timer2', timer2);
      store.setProp('timer3', timer3);
      store.setProp('plain', 'kept');

      action.disposeProp('timer1');
      expect(timer1.isActive, isFalse);
      expect(store.props.containsKey('timer1'), isFalse);

      action.disposeProps(({Object? key, Object? value}) => key == 'timer2');
      expect(timer2.isActive, isFalse);
      expect(timer3.isActive, isTrue);

      action.disposeProps();
      expect(timer3.isActive, isFalse);
      expect(store.props, {'plain': 'kept'});
    });

    test('stateTimestamp is the store state timestamp', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(1);
      store.dispatchSync(action);
      expect(action.stateTimestamp, store.stateTimestamp);
    });
  });

  group('ReduxAction dispatch methods', () {
    test('dispatchSync dispatches a sync action and returns its status', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);

      final status = action.dispatchSync(_AddAction(5));

      expect(store.state, 5);
      expect(status.isCompletedOk, isTrue);
      expect(
        () => action.dispatchSync(_AsyncAddAction(1)),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains('is async'),
          ),
        ),
      );
    });

    test('dispatchAndWait waits for the action', () async {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);

      final status1 = await action.dispatchAndWait(_AsyncAddAction(1));
      expect(store.state, 1);
      expect(status1.isCompletedOk, isTrue);
    });

    test('dispatchAll dispatches all actions and returns them', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);
      final a1 = _AddAction(1);
      final a2 = _AddAction(2);

      expect(action.dispatchAll([a1, a2]), [a1, a2]);
      expect(store.state, 3);
    });

    test('dispatchAndWaitAll waits for all actions', () async {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);
      final a1 = _AsyncAddAction(1);
      final a2 = _AsyncAddAction(2);

      expect(await action.dispatchAndWaitAll([a1, a2]), [a1, a2]);
      expect(store.state, 3);
      expect(a1.status.isCompletedOk, isTrue);
      expect(a2.status.isCompletedOk, isTrue);
    });
  });

  group('ReduxAction failure helpers', () {
    test(
      'isFailed, exceptionFor and clearExceptionFor delegate to the store',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AddAction(0)..setStore(store);

        expect(action.isFailed(_FailAction), isFalse);
        await store.dispatchAndWait(_FailAction());

        expect(action.isFailed(_FailAction), isTrue);
        expect(action.exceptionFor(_FailAction)?.message, 'failed');

        action.clearExceptionFor(_FailAction);
        expect(action.isFailed(_FailAction), isFalse);
        expect(action.exceptionFor(_FailAction), isNull);
      },
    );
  });

  group('ReduxAction wait helpers', () {
    test(
      'waitCondition completes when the state meets the condition',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AddAction(0)..setStore(store);

        final future = action.waitCondition((state) => state == 2);
        final changer = _AsyncAddAction(2);
        store.dispatch(changer);

        expect(await future, same(changer));
        expect(store.state, 2);
      },
    );

    test(
      'waitCondition completes immediately if the condition is true',
      () async {
        final store = Store<int>(initialState: 3);
        final action = _AddAction(0)..setStore(store);
        expect(await action.waitCondition((state) => state == 3), isNull);
      },
    );

    test('waitAllActions throws if the list of actions is empty', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);

      expect(
        () => action.waitAllActions([]),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            'You have to provide a non-empty list of actions.',
          ),
        ),
      );
    });

    test(
      'waitAllActions completes when all the given actions finish',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AddAction(0)..setStore(store);
        final a1 = _AsyncAddAction(1, delayMillis: 5);
        final a2 = _AsyncAddAction(10, delayMillis: 15);
        store.dispatch(a1);
        store.dispatch(a2);

        await action.waitAllActions([a1, a2]);

        expect(store.state, 11);
        expect(a1.status.isCompleted, isTrue);
        expect(a2.status.isCompleted, isTrue);
      },
    );

    test('waitAllActions throws if none of the actions is in progress, unless '
        'completeImmediately is true', () async {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(0)..setStore(store);
      final finished = _AddAction(1);
      store.dispatch(finished);

      expect(
        () => action.waitAllActions([finished]),
        throwsA(isA<StoreException>()),
      );
      await action.waitAllActions([finished], completeImmediately: true);
    });
  });

  group('ReduxAction wrapReduce', () {
    test('the default wrapReduce is not considered overridden', () {
      final action = _AddAction(1);
      expect(action.ifWrapReduceOverridden(), isFalse);
      expect(action.ifWrapReduceOverridden_Sync(), isFalse);
      expect(action.ifWrapReduceOverridden_Async(), isFalse);
      expect(action.wrapReduce(() => 123), isNull);
      expect(action.isSync(), isTrue);
    });
  });

  group('AbortDispatchException', () {
    test('all instances are equal and have the same hashCode', () {
      final a = AbortDispatchException();
      final b = AbortDispatchException();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == a, isTrue);
      expect(a, isNot(StoreException('x')));
    });

    test('thrown by reduce, aborts the dispatch without throwing', () async {
      final store = Store<int>(initialState: 0);
      final status = await store.dispatchAndWait(_AbortAction());
      expect(status.isDispatchAborted, isTrue);
      expect(status.wrappedError, AbortDispatchException());
      expect(store.state, 0);
    });
  });
}

class _AddAction extends ReduxAction<int> {
  _AddAction(this.amount);

  final int amount;

  @override
  int reduce() => state + amount;
}

class _AsyncAddAction extends ReduxAction<int> {
  _AsyncAddAction(this.amount, {this.delayMillis = 1});

  final int amount;
  final int delayMillis;

  @override
  Future<int> reduce() async {
    await Future<void>.delayed(Duration(milliseconds: delayMillis));
    return state + amount;
  }
}

class _RecorderAction extends ReduxAction<int> {
  Object? seenEnv;
  Object? seenProp;

  @override
  int? reduce() {
    seenEnv = env;
    seenProp = prop<int>('initial');
    setProp('setByAction', 'value');
    return null;
  }
}

class _FailAction extends ReduxAction<int> {
  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    throw const UserException('failed');
  }
}

class _AbortAction extends ReduxAction<int> {
  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    throw AbortDispatchException();
  }
}
