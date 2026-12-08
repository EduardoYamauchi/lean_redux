import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Failed action');

  Bdd(feature)
      .scenario('Checking if a SYNC action has failed.')
      .given('A SYNC action.')
      .when('The action is dispatched twice with `dispatch(action)`.')
      .and('The action fails the first time, but not the second time.')
      .then(
        'We can check that the action failed the first time, but not the second.',
      )
      .and(
        'We can get the action exception the first time, but null the second time.',
      )
      .and('We can clear the failing flag.')
      .run((_) async {
        final store = Store<State>(initialState: State(1));

        // When the SYNC action fails, the failed flag is set.
        expect(store.isFailed(SyncThatFailsAction), false);
        var actionFail = SyncThatFailsAction(true);
        store.dispatch(actionFail);
        expect(store.isFailed(SyncThatFailsAction), true);
        expect(
          store.exceptionFor(SyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );

        // When the same action is dispatched and does not fail, the failed flag is cleared.
        var actionSuccess = SyncThatFailsAction(false);
        store.dispatch(actionSuccess);
        expect(store.isFailed(SyncThatFailsAction), false);
        expect(store.exceptionFor(SyncThatFailsAction), null);

        // Test clearing the exception.

        // Fail it again.
        store.dispatch(SyncThatFailsAction(true));
        expect(store.isFailed(SyncThatFailsAction), true);
        expect(
          store.exceptionFor(SyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );

        // We clear the exception for ANOTHER action. It doesn't clear anything.
        store.clearExceptionFor(AsyncThatFailsAction);
        expect(store.isFailed(SyncThatFailsAction), true);
        expect(
          store.exceptionFor(SyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );

        // We clear the exception for the correct action. Now it's NOT failing anymore.
        store.clearExceptionFor(SyncThatFailsAction);
        expect(store.isFailed(SyncThatFailsAction), false);
        expect(store.exceptionFor(SyncThatFailsAction), null);
      });

  Bdd(feature)
      .scenario('Checking if an ASYNC action has failed.')
      .given('An ASYNC action.')
      .when('The action is dispatched twice with `dispatch(action)`.')
      .and('The action fails the first time, but not the second time.')
      .then(
        'We can check that the action failed the first time, but not the second.',
      )
      .and(
        'We can get the action exception the first time, but null the second time.',
      )
      .and('We can clear the failing flag.')
      .run((_) async {
        final store = Store<State>(initialState: State(1));

        // Initially, flag tells us it's NOT failing.
        expect(store.isFailed(AsyncThatFailsAction), false);
        var actionFail = AsyncThatFailsAction(true);

        // The action is dispatched, but it's ASYNC. We wait for it.
        await store.dispatch(actionFail);

        // Now it's failed.
        expect(store.isFailed(AsyncThatFailsAction), true);
        expect(
          store.exceptionFor(AsyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );

        // We clear the exception, so that it's NOT failing.
        store.clearExceptionFor(AsyncThatFailsAction);
        expect(store.isFailed(AsyncThatFailsAction), false);
        actionFail = AsyncThatFailsAction(true);

        // The action is dispatched, but it's ASYNC.
        store.dispatch(actionFail);

        // So, there was no time to fail.
        expect(store.isFailed(AsyncThatFailsAction), false);

        // We wait until it really finishes.
        await Future.delayed(const Duration(milliseconds: 50));

        // Now it's failed.
        expect(store.isFailed(AsyncThatFailsAction), true);
        expect(
          store.exceptionFor(AsyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );

        // We dispatch the same action type again.
        actionFail = AsyncThatFailsAction(true);
        store.dispatch(actionFail);

        // This act of dispatching it cleared the flag.
        expect(store.isFailed(AsyncThatFailsAction), false);

        // We wait until it really finishes, again.
        await Future.delayed(const Duration(milliseconds: 500));

        // Not it's failed, again.
        expect(store.isFailed(AsyncThatFailsAction), true);
        expect(
          store.exceptionFor(AsyncThatFailsAction),
          const UserException('Yes, it failed.'),
        );
      });
}

class State {
  final int count;

  State(this.count);
}

class SyncThatFailsAction extends ReduxAction<State> {
  final bool ifFails;

  SyncThatFailsAction(this.ifFails);

  @override
  State? reduce() {
    if (ifFails) throw const UserException('Yes, it failed.');
    return null;
  }
}

class AsyncThatFailsAction extends ReduxAction<State> {
  final bool ifFails;

  AsyncThatFailsAction(this.ifFails);

  @override
  Future<State?> reduce() async {
    await Future.delayed(const Duration(milliseconds: 1));
    if (ifFails) throw const UserException('Yes, it failed.');
    return null;
  }
}
