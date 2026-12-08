import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Dispatch');

  Bdd(feature)
      .scenario('Waiting for a dispatch to end.')
      .given('A SYNC or ASYNC action.')
      .when('The action is dispatched with `dispatch(action)`.')
      .then('The SYNC action changes the state synchronously.')
      .and('The ASYNC action changes the state asynchronously.')
      .run((_) async {
        final store = Store<State>(initialState: State(1));

        // The SYNC action changes the state synchronously.
        expect(store.state.count, 1);
        store.dispatch(IncrementSyncAction());
        expect(store.state.count, 2);

        // The ASYNC action does NOT change the state synchronously.
        store.dispatch(IncrementAsyncAction());
        expect(store.state.count, 2);

        // But the ASYNC action changes the state asynchronously.
        await Future.delayed(const Duration(milliseconds: 50));
        expect(store.state.count, 3);
      });

  Bdd(feature)
      .scenario(
        'Knowing when some action dispatched with `dispatch` is being processed.',
      )
      .given('A SYNC or ASYNC action.')
      .when('The action is dispatched.')
      .then(
        'We can check if the action is processing with `Store.isWaiting(action)`.',
      )
      .run((_) async {
        final store = Store<State>(initialState: State(1));

        // SYNC ACTION: isWaiting is always false.
        expect(store.isWaiting(IncrementSyncAction), false);
        expect(store.state.count, 1);

        var actionSync = IncrementSyncAction();
        store.dispatch(actionSync);
        expect(store.isWaiting(IncrementSyncAction), false);
        expect(store.state.count, 2);

        // ASYNC ACTION: isWaiting is true while we wait for it to finish.
        expect(store.isWaiting(IncrementAsyncAction), false);
        expect(store.state.count, 2);

        var actionAsync = IncrementAsyncAction();
        store.dispatch(actionAsync);
        expect(store.isWaiting(IncrementAsyncAction), true); // True!
        expect(store.state.count, 2);

        // Since it's ASYNC, it really waits until it finishes.
        await Future.delayed(const Duration(milliseconds: 50));

        expect(store.isWaiting(IncrementAsyncAction), false);
        expect(store.state.count, 3);
      });
}

class State {
  final int count;

  State(this.count);
}

class IncrementSyncAction extends ReduxAction<State> {
  @override
  State reduce() {
    return State(state.count + 1);
  }
}

class IncrementAsyncAction extends ReduxAction<State> {
  @override
  Future<State> reduce() async {
    await Future.delayed(const Duration(milliseconds: 1));
    return State(state.count + 1);
  }
}
