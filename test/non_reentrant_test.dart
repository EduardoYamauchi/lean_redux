import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Non reentrant actions');

  Bdd(feature)
      .scenario('Sync action non-reentrant does not call itself.')
      .given('A SYNC action that calls itself.')
      .and('The action is non-reentrant.')
      .when('The action is dispatched.')
      .then('It runs once.')
      .and('Does not result in a stack overflow.')
      .run((_) async {
        var store = Store<State>(initialState: State(1));

        expect(store.state.count, 1);
        store.dispatchSync(NonReentrantSyncCallsItselfAction());
        expect(store.state.count, 2);
      });

  Bdd(feature)
      .scenario('Async action non-reentrant does not call itself.')
      .given('An ASYNC action that calls itself.')
      .and('The action is non-reentrant.')
      .when('The action is dispatched.')
      .then('It runs once.')
      .and('Does not result in a stack overflow.')
      .run((_) async {
        var store = Store<State>(initialState: State(1));

        expect(store.state.count, 1);
        store.dispatch(NonReentrantAsyncCallsItselfAction());
        expect(store.state.count, 2);
      });

  Bdd(feature)
      .scenario(
        'Async action non-reentrant does start before an action of the same type finished.',
      )
      .given('An ASYNC action takes some time to finish.')
      .and('The action is non-reentrant.')
      .when('The action is dispatched.')
      .and(
        'Another action of the same type is dispatched before the previous one finished.',
      )
      .then('It runs only once.')
      .run((_) async {
        var store = Store<State>(initialState: State(1));

        // We start with count 1.
        expect(store.state.count, 1);
        expect(store.isWaiting(NonReentrantAsyncAction), false);

        // We dispatch an action that stays running until we let it finish,
        // and then increments 10.
        final firstCanFinish = Completer<void>();
        store.dispatch(NonReentrantAsyncAction(10, firstCanFinish.future));
        expect(store.isWaiting(NonReentrantAsyncAction), true);

        // So far, we still have count 1.
        expect(store.state.count, 1);

        // While the first one is still running, we dispatch ANOTHER action of
        // the same type that would increment 50.
        await Future.delayed(const Duration(milliseconds: 10));
        expect(store.isWaiting(NonReentrantAsyncAction), true);
        store.dispatch(NonReentrantAsyncAction(50, Future.value()));
        expect(store.isWaiting(NonReentrantAsyncAction), true);

        // We let the first action finish, and wait for all actions.
        firstCanFinish.complete();
        await store.waitActions();
        expect(store.isWaiting(NonReentrantAsyncAction), false);

        // The only action that ran was the first one, which incremented by 10 (1+10 = 11).
        // The second action was aborted.
        expect(store.state.count, 11);
      });
}

class State {
  final int count;

  State(this.count);

  @override
  String toString() => 'State($count)';
}

class NonReentrantSyncCallsItselfAction extends ReduxAction<State>
    with NonReentrant {
  @override
  State reduce() {
    dispatch(NonReentrantSyncCallsItselfAction());
    return State(state.count + 1);
  }
}

class NonReentrantAsyncCallsItselfAction extends ReduxAction<State>
    with NonReentrant {
  @override
  Future<State> reduce() async {
    dispatch(NonReentrantSyncCallsItselfAction());
    return State(state.count + 1);
  }
}

class NonReentrantAsyncAction extends ReduxAction<State> with NonReentrant {
  final int increment;
  final Future<void> canFinish;

  NonReentrantAsyncAction(this.increment, this.canFinish);

  @override
  Future<State> reduce() async {
    await canFinish;
    return State(state.count + increment);
  }
}
