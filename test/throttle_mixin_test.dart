import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Throttle actions');

  Bdd(feature)
      .scenario('Action is throttled when dispatched twice quickly')
      .given('An action with the Throttle mixin')
      .when('The action is dispatched twice within the throttle period')
      .then('It should only execute once')
      .run((_) async {
        //
        // A long throttle, so a slow machine can't let the period pass
        // between the two dispatches.
        var store = Store<AppState>(initialState: AppState(0));
        await store.dispatch(ThrottleAction(throttle: longThrottle));
        expect(store.state.count, 1);

        // Dispatch again immediately. This dispatch should be aborted.
        await store.dispatch(ThrottleAction(throttle: longThrottle));
        expect(store.state.count, 1);
      });

  Bdd(feature)
      .scenario('Action executes again after throttle period expires')
      .given('An action with the Throttle mixin')
      .when(
        'The action is dispatched, '
        'then after waiting for the throttle period, dispatched again',
      )
      .then('It should execute both times')
      .run((_) async {
        //
        var store = Store<AppState>(initialState: AppState(0));
        await store.dispatch(ThrottleAction());
        expect(store.state.count, 1);

        // Wait for a bit more than the default throttle (400 ms).
        await Future.delayed(const Duration(milliseconds: 400));
        await store.dispatch(ThrottleAction());
        expect(store.state.count, 2);
      });

  Bdd(feature)
      .scenario(
        'Two different actions with the same lock are throttled together',
      )
      .given('Two actions that override lockBuilder to return the same lock')
      .when('Both actions are dispatched in quick succession')
      .then('Only the first action should execute')
      .run((_) async {
        //
        var store = Store<AppState>(initialState: AppState(0));
        await store.dispatch(Throttle1Action(throttle: longThrottle));
        expect(store.state.count, 1);

        // Throttle2Action uses the same lock as Throttle1Action.
        await store.dispatch(Throttle2Action(throttle: longThrottle));
        expect(store.state.count, 1);
      });

  Bdd(feature)
      .scenario(
        'Two different actions with the same lock execute '
        'if throttle period expires',
      )
      .given('Two actions that override lockBuilder to return the same lock')
      .when(
        'The first action is dispatched, '
        'throttle period passes, then the second is dispatched',
      )
      .then('Both actions should execute')
      .run((_) async {
        //
        var store = Store<AppState>(initialState: AppState(0));
        await store.dispatch(Throttle1Action());
        expect(store.state.count, 1);

        await Future.delayed(const Duration(milliseconds: 400));
        await store.dispatch(Throttle2Action());
        expect(store.state.count, 2);
      });

  Bdd(feature)
      .scenario(
        'Actions with different runtime types '
        'are not throttled together',
      )
      .given('Two actions with the Throttle mixin but different runtime types')
      .when('Both actions are dispatched in quick succession')
      .then('Both should execute independently')
      .run((_) async {
        //
        var store = Store<AppState>(initialState: AppState(0));
        await store.dispatch(ThrottleAAction());
        expect(store.state.count, 1);

        await store.dispatch(ThrottleBAction());
        expect(store.state.count, 2);
      });
}

// A simple state that holds a count.
// Long enough that no CI machine stalls through it between two dispatches.
const longThrottle = 60000;

class AppState {
  final int count;

  AppState(this.count);

  AppState copy({int? count}) => AppState(count ?? this.count);

  @override
  String toString() => 'TestState($count)';
}

// An action that uses the Throttle mixin to increment the state.
class ThrottleAction extends ReduxAction<AppState> with Throttle {
  ThrottleAction({this.throttle = 300});

  @override
  final int throttle;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

// Two actions that override lockBuilder to return the same lock.
class Throttle1Action extends ReduxAction<AppState> with Throttle {
  Throttle1Action({this.throttle = 300});

  @override
  final int throttle;

  @override
  Object? lockBuilder() => 'sharedLock';

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

class Throttle2Action extends ReduxAction<AppState> with Throttle {
  Throttle2Action({this.throttle = 300});

  @override
  final int throttle;

  @override
  Object? lockBuilder() => 'sharedLock';

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

// Two actions with default lock (their runtime types differ).
class ThrottleAAction extends ReduxAction<AppState> with Throttle {
  @override
  int throttle = 300;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}

class ThrottleBAction extends ReduxAction<AppState> with Throttle {
  @override
  int throttle = 300;

  @override
  AppState reduce() {
    return state.copy(count: state.count + 1);
  }
}
