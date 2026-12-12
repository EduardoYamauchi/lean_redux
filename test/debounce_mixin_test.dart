import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Debounce actions');

  Bdd(feature)
      .scenario(
        'Sync action is debounced when dispatched multiple times quickly',
      )
      .given('A sync action with the Debounce mixin')
      .when(
        'The action is dispatched multiple times within the debounce period',
      )
      .then('It should only execute once after the debounce period')
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAction());
        store.dispatch(DebounceAction());
        store.dispatch(DebounceAction());
        expect(store.state.count, 0);

        // Wait for the debounced run. A slow CI machine can take longer than the
        // debounce period, so wait for the state instead of a fixed time.
        await store.waitCondition((s) => s.count == 1, timeoutMillis: 5000);

        // The other dispatches never run, even after another debounce period.
        await Future.delayed(const Duration(milliseconds: 200));
        expect(store.state.count, 1);
      });

  Bdd(feature)
      .scenario(
        'Async action is debounced when dispatched multiple times quickly',
      )
      .given('An async action with the Debounce mixin')
      .when(
        'The action is dispatched multiple times within the debounce period',
      )
      .then('It should only execute once after the debounce period')
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAsyncAction());
        store.dispatch(DebounceAsyncAction());
        store.dispatch(DebounceAsyncAction());
        expect(store.state.count, 0);

        // Wait for the debounced run. A slow CI machine can take longer than the
        // debounce period, so wait for the state instead of a fixed time.
        await store.waitCondition((s) => s.count == 1, timeoutMillis: 5000);

        // The other dispatches never run, even after another debounce period.
        await Future.delayed(const Duration(milliseconds: 200));
        expect(store.state.count, 1);
      });

  Bdd(feature)
      .scenario('A sync action executes again after debounce period expires')
      .given('A sync action with the Debounce mixin')
      .when(
        'The action is dispatched, '
        'then after waiting for the debounce period, dispatched again',
      )
      .then('Each dispatch should execute after the debounce period')
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAction());
        expect(store.state.count, 0);

        // Wait for the debounced run, however long a slow machine takes.
        await store.waitCondition((s) => s.count == 1, timeoutMillis: 5000);

        store.dispatch(DebounceAction());
        expect(store.state.count, 1);

        await store.waitCondition((s) => s.count == 2, timeoutMillis: 5000);
      });

  Bdd(feature)
      .scenario('An async action executes again after debounce period expires')
      .given('An async action with the Debounce mixin')
      .when(
        'The action is dispatched, '
        'then after waiting for the debounce period, dispatched again',
      )
      .then('Each dispatch should execute after the debounce period')
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAsyncAction());
        expect(store.state.count, 0);

        // Wait for the debounced run, however long a slow machine takes.
        await store.waitCondition((s) => s.count == 1, timeoutMillis: 5000);

        store.dispatch(DebounceAsyncAction());
        expect(store.state.count, 1);

        await store.waitCondition((s) => s.count == 2, timeoutMillis: 5000);
      });

  Bdd(feature)
      .scenario(
        'Sync actions with different runtime types are not debounced together',
      )
      .given(
        'Two sync actions with the Debounce mixin but different runtime types',
      )
      .when('Both actions are dispatched in quick succession')
      .then(
        'Each action should execute independently after their debounce periods',
      )
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAAction());
        store.dispatch(DebounceBAction());
        expect(store.state.count, 0);

        // Both run. Debounced together, only one would run and this would time out.
        await store.waitCondition((s) => s.count == 2, timeoutMillis: 5000);
      });

  Bdd(feature)
      .scenario(
        'Async actions with different runtime types are not debounced together',
      )
      .given(
        'Two async actions with the Debounce mixin but different runtime types',
      )
      .when('Both actions are dispatched in quick succession')
      .then(
        'Each action should execute independently after their debounce periods',
      )
      .run((_) async {
        var store = Store<AppState>(initialState: AppState(0));
        store.dispatch(DebounceAAsyncAction());
        store.dispatch(DebounceBAsyncAction());
        expect(store.state.count, 0);

        // Both run. Debounced together, only one would run and this would time out.
        await store.waitCondition((s) => s.count == 2, timeoutMillis: 5000);
      });
}

// A simple state that holds a count.
class AppState {
  final int count;

  AppState(this.count);

  AppState copy({int? count}) => AppState(count ?? this.count);

  @override
  String toString() => 'AppState($count)';
}

// An action that uses the Debounce mixin to increment the state.
class DebounceAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

// Two actions that override lockBuilder to return the same lock.
class Debounce1Action extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

class Debounce2Action extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

// Two actions with default lock (their runtime types differ).
class DebounceAAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 200;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

class DebounceBAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 200;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

// Async versions:

// An action that uses the Debounce mixin to increment the state.
class DebounceAsyncAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(count: state.count + 1);
  }
}

// Two actions that override lockBuilder to return the same lock.
class Debounce1AsyncAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(count: state.count + 1);
  }
}

class Debounce2AsyncAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 100;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(count: state.count + 1);
  }
}

// Two actions with default lock (their runtime types differ).
class DebounceAAsyncAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 200;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(count: state.count + 1);
  }
}

class DebounceBAsyncAction extends ReduxAction<AppState> with Debounce {
  @override
  int debounce = 200;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(count: state.count + 1);
  }
}
