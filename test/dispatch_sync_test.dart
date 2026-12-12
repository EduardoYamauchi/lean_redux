import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('DispatchSync');

  Bdd(feature)
      .scenario('DispatchSync only dispatches SYNC actions.')
      .given('A SYNC or ASYNC action.')
      .when('The action is dispatched with `dispatchSync(action)`.')
      .then('It throws a `StoreException` when the action is ASYNC.')
      .and('It fails synchronously.')
      .note(
        'We have to separately test with async "before", async "reduce", '
        'and both "before" and "reduce" being async, because they fail in different ways.',
      )
      .run((_) async {
        var store = Store<State>(initialState: State(1));

        // Works
        store.dispatchSync(IncrementSyncAction());

        // Fails synchronously with a `StoreException`.
        expect(
          () => store.dispatchSync(IncrementAsyncBeforeAction()),
          throwsA(isA<StoreException>()),
        );
        expect(
          () => store.dispatchSync(IncrementAsyncReduceAction()),
          throwsA(isA<StoreException>()),
        );
        expect(
          () => store.dispatchSync(IncrementAsyncBeforeReduceAction()),
          throwsA(isA<StoreException>()),
        );
      });
}

class State {
  final int count;

  State(this.count);
}

class IncrementSyncAction extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);
}

class IncrementAsyncBeforeAction extends ReduxAction<State> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 10));
  }

  @override
  State reduce() => State(state.count + 1);
}

class IncrementAsyncReduceAction extends ReduxAction<State> {
  @override
  Future<State> reduce() async {
    return State(state.count + 1);
  }
}

class IncrementAsyncBeforeReduceAction extends ReduxAction<State> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 10));
  }

  @override
  Future<State> reduce() async {
    return State(state.count + 1);
  }
}
