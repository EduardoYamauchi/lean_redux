import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

void main() {
  group('dispatchAll', () {
    test('dispatches all actions in parallel and returns the same list', () {
      final store = Store<int>(initialState: 0);
      final sync1 = _AddAction(1);
      final sync2 = _AddAction(10);
      final async1 = _AsyncAddAction(100);

      final result = store.dispatchAll([sync1, sync2, async1]);

      expect(result, [sync1, sync2, async1]);
      // Sync actions finish immediately, the async one is still in progress.
      expect(store.state, 11);
      expect(sync1.status.isCompletedOk, isTrue);
      expect(sync2.status.isCompletedOk, isTrue);
      expect(async1.status.isDispatched, isTrue);
      expect(async1.status.isCompleted, isFalse);
      expect(store.isWaiting(async1), isTrue);
    });

    test('with notify false, the onChange stream is not notified', () async {
      final store = Store<int>(initialState: 0);
      final emitted = <int>[];
      final subscription = store.onChange.listen(emitted.add);

      store.dispatchAll([_AddAction(1), _AddAction(2)], notify: false);
      await Future<void>.delayed(Duration.zero);

      expect(store.state, 3);
      expect(emitted, isEmpty);

      store.dispatchAll([_AddAction(3)]);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, [6]);
      await subscription.cancel();
    });
  });

  group('dispatchAndWaitAll', () {
    test(
      'resolves only after all actions finish, returning the same list',
      () async {
        final store = Store<int>(initialState: 0);
        final slow = _AsyncAddAction(1, delayMillis: 20);
        final fast = _AsyncAddAction(10, delayMillis: 1);
        final sync = _AddAction(100);

        final result = await store.dispatchAndWaitAll([slow, fast, sync]);

        expect(result, [slow, fast, sync]);
        expect(store.state, 111);
        expect(slow.status.isCompletedOk, isTrue);
        expect(fast.status.isCompletedOk, isTrue);
        expect(sync.status.isCompletedOk, isTrue);
        expect(store.actionsInProgress(), isEmpty);
      },
    );

    test('with notify false, the onChange stream is not notified', () async {
      final store = Store<int>(initialState: 0);
      final emitted = <int>[];
      final subscription = store.onChange.listen(emitted.add);

      await store.dispatchAndWaitAll([
        _AsyncAddAction(1),
        _AddAction(2),
      ], notify: false);
      await Future<void>.delayed(Duration.zero);

      expect(store.state, 3);
      expect(emitted, isEmpty);
      await subscription.cancel();
    });
  });

  test(
    'dispatching the same action instance twice throws a StoreException',
    () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(1);
      store.dispatch(action);
      expect(store.state, 1);

      expect(
        () => store.dispatch(action),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains('The action was already dispatched'),
          ),
        ),
      );
      expect(store.state, 1, reason: 'The reducer must not run again.');
    },
  );

  group('shutdown', () {
    test('after shutdown the store does not accept dispatches and the '
        'mixin locks are cleared', () async {
      final store = Store<int>(initialState: 0);
      store.internalMixinProps.throttleLockMap['key'] = DateTime.now();
      store.internalMixinProps.debounceLockMap['key'] = 1;
      expect(store.isShutdown, isFalse);

      store.shutdown();

      expect(store.isShutdown, isTrue);
      expect(store.internalMixinProps.throttleLockMap, isEmpty);
      expect(store.internalMixinProps.debounceLockMap, isEmpty);

      final syncAction = _AddAction(1);
      final status = store.dispatch(syncAction) as ActionStatus;
      expect(status.isDispatchAborted, isTrue);
      expect(store.state, 0);

      final asyncStatus = await store.dispatchAndWait(_AsyncAddAction(1));
      expect(asyncStatus.isDispatchAborted, isTrue);
      expect(store.state, 0);
    });

    test(
      'an async action in progress does not change the state after shutdown',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AsyncAddAction(1, delayMillis: 10);
        final future = store.dispatchAndWait(action);

        store.shutdown();
        await future;

        expect(store.state, 0);
      },
    );
  });

  group('waitActions with an empty list of types', () {
    test(
      'with an empty list, waits until no actions are in progress',
      () async {
        final store = Store<int>(initialState: 0);
        store.dispatch(_AsyncAddAction(1, delayMillis: 5));
        store.dispatch(_AsyncAddAction(10, delayMillis: 15));

        await store.waitActions(types: []);

        expect(store.state, 11);
        expect(store.actionsInProgress(), isEmpty);
      },
    );

    test('with an empty list and no actions in progress, throws unless '
        'completeImmediately is true', () async {
      final store = Store<int>(initialState: 0);

      expect(
        () => store.waitActions(types: []),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains('No actions were in progress'),
          ),
        ),
      );

      await store.waitActions(types: [], completeImmediately: true);
    });
  });

  group('actions in progress', () {
    test('copyActionsInProgress returns an independent copy', () async {
      final store = Store<int>(initialState: 0);
      final action = _AsyncAddAction(1);
      final future = store.dispatchAndWait(action);

      final copy = store.copyActionsInProgress();
      expect(copy, {action});

      copy.clear();
      expect(store.actionsInProgress(), {action});

      await future;
      expect(store.actionsInProgress(), isEmpty);
    });

    test(
      'actionsInProgressEqualTo compares by the actions themselves',
      () async {
        final store = Store<int>(initialState: 0);
        final action1 = _AsyncAddAction(1);
        final action2 = _AsyncAddAction(2);
        final other = _AsyncAddAction(3);

        store.dispatch(action1);
        store.dispatch(action2);

        expect(store.actionsInProgressEqualTo({action1, action2}), isTrue);
        expect(store.actionsInProgressEqualTo({action1}), isFalse);
        expect(store.actionsInProgressEqualTo({action1, other}), isFalse);

        await store.waitActions(actions: [action1, action2]);
        expect(store.actionsInProgressEqualTo({}), isTrue);
      },
    );
  });

  test(
    'getConnectorTester runs the StoreConnector onInit and onDispose',
    () async {
      final store = Store<int>(initialState: 0);
      final tester = store.getConnectorTester<int>(const _MyConnector());

      tester.runOnInit();
      expect(store.state, 1);

      tester.runOnDispose();
      expect(store.state, 0);
    },
  );

  group('ActionStatus', () {
    test('toString shows all fields', () {
      final error = StateError('x');
      final status = ActionStatus(
        isDispatched: true,
        hasFinishedMethodBefore: true,
        hasFinishedMethodReduce: false,
        hasFinishedMethodAfter: true,
        isDispatchAborted: false,
        originalError: error,
        wrappedError: 'wrapped',
      );

      expect(
        status.toString(),
        'ActionStatus{'
        'isDispatched: true, '
        'hasFinishedMethodBefore: true, '
        'hasFinishedMethodReduce: false, '
        'hasFinishedMethodAfter: true, '
        'isDispatchAborted: false, '
        'originalError: $error, '
        'wrappedError: wrapped'
        '}',
      );
    });

    test('equality and hashCode compare all fields', () {
      ActionStatus build({bool reduce = true, Object? error}) => ActionStatus(
        isDispatched: true,
        hasFinishedMethodBefore: true,
        hasFinishedMethodReduce: reduce,
        hasFinishedMethodAfter: true,
        originalError: error,
        wrappedError: error,
      );

      expect(build(), build());
      expect(build().hashCode, build().hashCode);
      expect(build(), isNot(build(reduce: false)));
      expect(build(), isNot(build(error: 'e')));
      expect(build(error: 'e'), build(error: 'e'));

      final status = build();
      expect(status == status, isTrue);
      // ignore: unrelated_type_equality_checks
      expect(status == 'not a status', isFalse);
    });

    test('the status of a dispatched action equals an equivalent status', () {
      final store = Store<int>(initialState: 0);
      final status = store.dispatchSync(_AddAction(1));
      expect(
        status,
        const ActionStatus(
          isDispatched: true,
          hasFinishedMethodBefore: true,
          hasFinishedMethodReduce: true,
          hasFinishedMethodAfter: true,
        ),
      );
    });

    test('an async action whose sync before throws still runs after', () async {
      final store = Store<int>(initialState: 0);
      final action = _BeforeThrowsAsyncAction();

      await expectLater(
        store.dispatchAndWait(action),
        throwsA(isA<StateError>()),
      );

      expect(action.afterCalls, 1);
      expect(store.state, 0);
      expect(action.status.isCompletedFailed, isTrue);
      expect(action.status.hasFinishedMethodBefore, isFalse);
      expect(action.status.originalError, isA<StateError>());
    });

    test('an async action that completes goes through every status', () async {
      final store = Store<int>(initialState: 0);
      final action = _AsyncAddAction(1);
      final status = await store.dispatchAndWait(action);

      expect(store.state, 1);
      expect(status, action.status);
      expect(
        status,
        const ActionStatus(
          isDispatched: true,
          hasFinishedMethodBefore: true,
          hasFinishedMethodReduce: true,
          hasFinishedMethodAfter: true,
        ),
      );
    });
  });
}

class _BeforeThrowsAsyncAction extends ReduxAction<int> {
  int afterCalls = 0;

  @override
  void before() => throw StateError('before');

  @override
  Future<int> reduce() async {
    await Future<void>.value();
    return state + 1;
  }

  @override
  void after() => afterCalls++;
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

class _MyConnector extends StatelessWidget {
  const _MyConnector();

  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
    converter: (store) => store.state,
    onInit: (store) => store.dispatch(_AddAction(1)),
    onDispose: (store) => store.dispatch(_AddAction(-1)),
    builder: (context, value) => const SizedBox(),
  );
}
