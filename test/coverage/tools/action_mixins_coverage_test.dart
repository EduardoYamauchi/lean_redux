import 'dart:async';

import 'package:flutter_test/flutter_test.dart' hide Retry;
import 'package:lean_redux/lean_redux.dart';

class DefaultRetryAction extends ReduxAction<int> with Retry<int> {
  @override
  int reduce() => state + 1;
}

/// Overrides only the save, so the default [reloadValue] is used.
class SaveOnlyAction extends ReduxAction<int> with OptimisticUpdate<int> {
  SaveOnlyAction(this.value);

  final int value;
  final saved = <Object?>[];

  @override
  Object? newValue() => value;

  @override
  Object? getValueFromState(int state) => state;

  @override
  int applyState(Object? value, int state) => value as int;

  @override
  Future<void> saveValue(Object? newValue) async => saved.add(newValue);
}

/// Overrides neither the save nor the reload.
class NoSaveNoReloadAction extends ReduxAction<int> with OptimisticUpdate<int> {
  NoSaveNoReloadAction(this.value);

  final int value;

  @override
  Object? newValue() => value;

  @override
  Object? getValueFromState(int state) => state;

  @override
  int applyState(Object? value, int state) => value as int;
}

class DefaultThrottleAction extends ReduxAction<int> with Throttle<int> {
  @override
  int reduce() => state + 1;
}

// The tests below run on the real clock, which the Throttle mixin reads with
// DateTime.now(). A 60 second throttle can't end while a test runs, even on a
// slow CI machine, so "aborted" checks can't fail by accident.

class LongThrottleAction extends ReduxAction<int> with Throttle<int> {
  @override
  int get throttle => 60000;

  @override
  int reduce() => state + 1;
}

class OtherThrottleAction extends ReduxAction<int> with Throttle<int> {
  @override
  int get throttle => 60000;

  @override
  int reduce() => state + 10;
}

/// Shares the lock with [LongThrottleAction], but ignores the throttle.
class IgnoreThrottleAction extends ReduxAction<int> with Throttle<int> {
  @override
  bool get ignoreThrottle => true;

  @override
  Object? lockBuilder() => LongThrottleAction;

  @override
  int reduce() => state + 100;
}

class FailingThrottleAction extends ReduxAction<int> with Throttle<int> {
  FailingThrottleAction({required this.fail, required this.shouldRemoveLock});

  final bool fail;
  final bool shouldRemoveLock;

  @override
  int get throttle => 60000;

  @override
  bool get removeLockOnError => shouldRemoveLock;

  @override
  int reduce() {
    if (fail) throw const UserException('failed');
    return state + 1;
  }
}

class DefaultDebounceAction extends ReduxAction<int> with Debounce<int> {
  @override
  Future<int> reduce() async => state + 1;
}

class FastDebounceAction extends ReduxAction<int> with Debounce<int> {
  FastDebounceAction([this.lock = 'a']);

  final String lock;

  @override
  int get debounce => 5;

  @override
  Object? lockBuilder() => lock;

  @override
  Future<int> reduce() async => state + 1;
}

class DefaultUnlimitedRetryAction extends ReduxAction<int>
    with UnlimitedRetryCheckInternet<int> {
  @override
  bool? get internetOnOffSimulation => true;

  @override
  Future<int> reduce() async => state + 1;
}

class FastUnlimitedRetryAction extends ReduxAction<int>
    with UnlimitedRetryCheckInternet<int> {
  FastUnlimitedRetryAction({this.failures = 0, this.customMultiplier = 3});

  /// How many times the reducer fails before succeeding.
  final int failures;
  final double customMultiplier;
  final messages = <String>[];
  int reduceCalls = 0;

  @override
  Duration get initialDelay => const Duration(milliseconds: 1);

  @override
  double get multiplier => customMultiplier;

  @override
  Duration get maxDelay => const Duration(milliseconds: 4);

  @override
  Duration get maxDelayNoInternet => const Duration(milliseconds: 2);

  @override
  bool? get internetOnOffSimulation => true;

  @override
  void printRetries(String message) => messages.add(message);

  @override
  Future<int> reduce() async {
    reduceCalls++;
    if (reduceCalls <= failures) throw StateError('failure $reduceCalls');
    return state + 1;
  }
}

void main() {
  group('Retry', () {
    test('The default initial delay is 350 milliseconds.', () {
      final action = DefaultRetryAction();
      expect(action.initialDelay, const Duration(milliseconds: 350));
      expect(action.multiplier, 2);
      expect(action.maxRetries, 3);
    });
  });

  group('OptimisticUpdate', () {
    test('When reloadValue is not provided, the reload step is skipped '
        'and the saved value is kept.', () async {
      final store = Store<int>(initialState: 1);
      final action = SaveOnlyAction(10);

      expect(() => action.reloadValue(), throwsUnimplementedError);

      final status = await store.dispatchAndWait(action);

      expect(status.isCompletedOk, isTrue);
      expect(action.saved, [10]);
      expect(store.state, 10);
    });

    test('When saveValue is not provided, saving fails, '
        'and the optimistic change is rolled back.', () async {
      final store = Store<int>(initialState: 1);
      final action = NoSaveNoReloadAction(10);

      expect(() => action.saveValue(10), throwsUnimplementedError);

      final status = await store.dispatchAndWait(action);

      expect(status.isCompletedOk, isTrue);
      expect(store.state, 1);
    });
  });

  group('Throttle', () {
    test('The default throttle is 1 second.', () {
      expect(DefaultThrottleAction().throttle, 1000);
    });

    test('A second dispatch inside the throttle period is aborted.', () async {
      final store = Store<int>(initialState: 0);

      final status1 = await store.dispatchAndWait(LongThrottleAction());
      final status2 = await store.dispatchAndWait(LongThrottleAction());

      expect(status1.isCompletedOk, isTrue);
      expect(status2.isDispatchAborted, isTrue);
      expect(store.state, 1);
    });

    test(
      'removeAllLocks lets all throttled actions run again right away.',
      () async {
        final store = Store<int>(initialState: 0);

        await store.dispatchAndWait(LongThrottleAction());
        await store.dispatchAndWait(OtherThrottleAction());
        expect(store.state, 11);

        // Both are throttled now.
        final action = LongThrottleAction();
        final status = await store.dispatchAndWait(action);
        expect(status.isDispatchAborted, isTrue);
        expect(
          (await store.dispatchAndWait(
            OtherThrottleAction(),
          )).isDispatchAborted,
          isTrue,
        );
        expect(store.state, 11);
        expect(
          store.internalMixinProps.throttleLockMap.keys,
          containsAll([LongThrottleAction, OtherThrottleAction]),
        );

        action.removeAllLocks();
        expect(store.internalMixinProps.throttleLockMap, isEmpty);

        await store.dispatchAndWait(LongThrottleAction());
        await store.dispatchAndWait(OtherThrottleAction());
        expect(store.state, 22);
      },
    );

    test('An action that ignores the throttle always runs, '
        'and restarts the throttle period of its lock.', () async {
      final store = Store<int>(initialState: 0);

      await store.dispatchAndWait(IgnoreThrottleAction());
      await store.dispatchAndWait(IgnoreThrottleAction());
      expect(store.state, 200);

      // The lock was set by IgnoreThrottleAction, so this one is throttled.
      final status = await store.dispatchAndWait(LongThrottleAction());
      expect(status.isDispatchAborted, isTrue);
      expect(store.state, 200);

      // It keeps running even while the lock is active.
      await store.dispatchAndWait(IgnoreThrottleAction());
      expect(store.state, 300);
    });
    test('With removeLockOnError, a failed action removes the lock, '
        'so it can be dispatched again right away.', () async {
      final store = Store<int>(initialState: 0);

      await store.dispatchAndWait(
        FailingThrottleAction(fail: true, shouldRemoveLock: true),
      );
      expect(store.internalMixinProps.throttleLockMap, isEmpty);

      final status = await store.dispatchAndWait(
        FailingThrottleAction(fail: false, shouldRemoveLock: true),
      );
      expect(status.isCompletedOk, isTrue);
      expect(store.state, 1);
    });

    test(
      'Without removeLockOnError, a failed action keeps the lock.',
      () async {
        final store = Store<int>(initialState: 0);

        await store.dispatchAndWait(
          FailingThrottleAction(fail: true, shouldRemoveLock: false),
        );
        expect(store.internalMixinProps.throttleLockMap.keys, [
          FailingThrottleAction,
        ]);

        final status = await store.dispatchAndWait(
          FailingThrottleAction(fail: false, shouldRemoveLock: false),
        );
        expect(status.isDispatchAborted, isTrue);
        expect(store.state, 0);
      },
    );
  });

  group('Debounce', () {
    test('The default debounce is 333 milliseconds.', () {
      expect(DefaultDebounceAction().debounce, 333);
    });

    test('removeAllLocks clears the locks of all debounced actions.', () async {
      final store = Store<int>(initialState: 0);

      final actionA = FastDebounceAction('a');
      final futureA = store.dispatchAndWait(actionA);
      final futureB = store.dispatchAndWait(FastDebounceAction('b'));

      expect(store.internalMixinProps.debounceLockMap.keys, ['a', 'b']);

      actionA.removeAllLocks();
      expect(store.internalMixinProps.debounceLockMap, isEmpty);

      await futureA;
      await futureB;

      // New dispatches are debounced normally again.
      final before = store.state;
      await store.dispatchAndWait(FastDebounceAction('a'));
      expect(store.state, before + 1);
      expect(store.internalMixinProps.debounceLockMap, isEmpty);
    });
  });

  group('UnlimitedRetryCheckInternet', () {
    test('Has the documented default delays and unlimited retries.', () {
      final action = DefaultUnlimitedRetryAction();

      expect(action.initialDelay, const Duration(milliseconds: 350));
      expect(action.multiplier, 2);
      expect(action.maxRetries, -1);
      expect(action.maxDelay, const Duration(seconds: 5));
      expect(action.maxDelayNoInternet, const Duration(seconds: 1));
      expect(action.attempts, 0);
    });

    test('By default, prints the first try to the console.', () async {
      final store = Store<int>(initialState: 0);
      final printed = <String>[];

      await runZoned(
        () => store.dispatchAndWait(DefaultUnlimitedRetryAction()),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      );

      expect(store.state, 1);
      expect(printed, ['Trying DefaultUnlimitedRetryAction.']);
    });

    test('nextDelay starts with initialDelay, grows by the multiplier, '
        'and is capped by maxDelay when there is internet.', () {
      final action = FastUnlimitedRetryAction();

      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 1),
      );
      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 3),
      );
      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 4),
      );
      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 4),
      );
    });

    test(
      'nextDelay is capped by maxDelayNoInternet when there is no internet.',
      () {
        final action = FastUnlimitedRetryAction();

        expect(
          action.nextDelay(hasInternet: false),
          const Duration(milliseconds: 1),
        );
        expect(
          action.nextDelay(hasInternet: false),
          const Duration(milliseconds: 2),
        );
        expect(
          action.nextDelay(hasInternet: false),
          const Duration(milliseconds: 2),
        );
      },
    );

    test('A multiplier that is not greater than 1 is replaced by 2.', () {
      final action = FastUnlimitedRetryAction(customMultiplier: 1);

      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 1),
      );
      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 2),
      );
      expect(
        action.nextDelay(hasInternet: true),
        const Duration(milliseconds: 4),
      );
    });

    test('When the reducer fails with internet available, it retries '
        'until the reducer succeeds.', () async {
      final store = Store<int>(initialState: 0);
      final action = FastUnlimitedRetryAction(failures: 3);

      final status = await store.dispatchAndWait(action);

      expect(status.isCompletedOk, isTrue);
      expect(store.state, 1);
      expect(action.reduceCalls, 4);
      expect(action.attempts, 3);
      expect(action.messages, [
        'Trying FastUnlimitedRetryAction.',
        'Retrying FastUnlimitedRetryAction (attempt 1).',
        'Retrying FastUnlimitedRetryAction (attempt 2).',
        'Retrying FastUnlimitedRetryAction (attempt 3).',
      ]);
    });
  });
}
