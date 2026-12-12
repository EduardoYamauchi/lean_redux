import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

/// Runs [body] in a guarded zone and returns the errors thrown asynchronously.
Future<List<Object>> _collectAsyncErrors(FutureOr<void> Function() body) {
  final errors = <Object>[];
  final done = Completer<List<Object>>();
  runZonedGuarded(() async {
    try {
      await body();
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      done.complete(errors);
    }
  }, (error, stackTrace) => errors.add(error));
  return done.future;
}

void main() {
  group('StateObserver', () {
    test('is called with the error, and prevState equal to newState, when the '
        'action fails', () {
      final observer = _RecordingStateObserver();
      final store = Store<int>(initialState: 7, stateObservers: [observer]);
      final error = StateError('reduce failed');

      expect(() => store.dispatch(_ThrowAction(error)), throwsA(same(error)));

      expect(observer.records, hasLength(1));
      final record = observer.records.single;
      expect(record.action, isA<_ThrowAction>());
      expect(record.prevState, 7);
      expect(record.newState, 7);
      expect(record.error, same(error));
      expect(record.dispatchCount, 1);
    });

    test('is called with no error when the action succeeds', () {
      final observer = _RecordingStateObserver();
      final store = Store<int>(initialState: 7, stateObservers: [observer]);

      store.dispatchSync(_AddAction(1));

      expect(observer.records.single.prevState, 7);
      expect(observer.records.single.newState, 8);
      expect(observer.records.single.error, isNull);
    });
  });

  group('ErrorObserver', () {
    test('returning true throws the error, after observing it', () {
      final observer = _RecordingErrorObserver(result: true);
      final store = Store<int>(initialState: 0, errorObserver: observer);
      final error = StateError('boom');
      final action = _ThrowAction(error);

      expect(() => store.dispatch(action), throwsA(same(error)));
      expect(observer.errors, [error]);
      expect(observer.actions, [action]);
      expect(observer.stores, [store]);
    });

    test('returning false swallows the error, even a UserException', () async {
      final observer = _RecordingErrorObserver(result: false);
      final store = Store<int>(initialState: 0, errorObserver: observer);

      final status =
          store.dispatch(_ThrowAction(StateError('boom'))) as ActionStatus;
      expect(status.isCompletedFailed, isTrue);
      expect(status.originalError, isA<StateError>());

      const userError = UserException('user');
      await store.dispatchAndWait(_AsyncThrowAction(userError));
      expect(observer.errors.last, same(userError));
    });

    test('receives the error after it was processed by the action wrapError '
        'and the GlobalWrapError', () {
      final observer = _RecordingErrorObserver(result: false);
      final store = Store<int>(
        initialState: 0,
        errorObserver: observer,
        globalWrapError: _AppendGlobalWrapError(),
      );

      store.dispatch(_ThrowWithWrapErrorAction(StateError('x')));

      expect(observer.errors.single, 'action-wrapped+global-wrapped');
    });

    test('if it throws, the error is thrown, and the observer error is '
        'reported after the async gap', () async {
      final store = Store<int>(
        initialState: 0,
        errorObserver: _ThrowingErrorObserver(),
      );
      final error = StateError('original');
      Object? syncError;

      final asyncErrors = await _collectAsyncErrors(() {
        try {
          store.dispatch(_ThrowAction(error));
        } catch (e) {
          syncError = e;
        }
      });

      expect(syncError, same(error));
      expect(asyncErrors, hasLength(1));
      expect(
        asyncErrors.single.toString(),
        allOf(
          startsWith(
            "Method 'ErrorObserver.observe()' has thrown an error "
            "'observer-failure' when observing error",
          ),
          contains('original'),
        ),
      );
    });

    test('SwallowErrorObserver swallows all errors', () async {
      final store = Store<int>(
        initialState: 0,
        errorObserver: SwallowErrorObserver(),
      );

      final status =
          store.dispatch(_ThrowAction(StateError('boom'))) as ActionStatus;
      expect(status.originalError, isA<StateError>());

      final asyncStatus = await store.dispatchAndWait(
        _AsyncThrowAction(const UserException('user')),
      );
      expect(asyncStatus.isCompletedFailed, isTrue);
      expect(store.state, 0);
    });

    test('DevelopmentErrorObserver swallows UserExceptions, which are still '
        'queued', () async {
      final store = Store<int>(
        initialState: 0,
        errorObserver: DevelopmentErrorObserver(),
      );

      await store.dispatchAndWait(
        _AsyncThrowAction(const UserException('user error')),
      );

      expect(store.errors.map((e) => e.message), ['user error']);
    });

    test('DevelopmentErrorObserver still throws errors that are not '
        'UserExceptions', () async {
      final store = Store<int>(
        initialState: 0,
        errorObserver: DevelopmentErrorObserver(),
      );
      final error = StateError('dev error');
      Object? syncError;

      // The observer also dispatches a UserExceptionAction in a microtask.
      // See the skipped test below for why that dispatch fails, so its
      // asynchronous error is contained here and not asserted.
      await _collectAsyncErrors(() {
        try {
          store.dispatch(_ThrowAction(error));
        } catch (e) {
          syncError = e;
        }
      });

      expect(syncError, same(error));
      expect(store.state, 0);
    });

    test('DevelopmentErrorObserver queues other errors as UserExceptions '
        '(typed store)', () async {
      final store = Store<int>(
        initialState: 0,
        errorObserver: DevelopmentErrorObserver(),
      );
      final error = StateError('dev error');

      final asyncErrors = await _collectAsyncErrors(() {
        expect(() => store.dispatch(_ThrowAction(error)), throwsA(same(error)));
      });

      expect(asyncErrors, isEmpty);
      expect(store.errors.single.message, error.toString());
      expect(store.errors.single.hardCause, same(error));
    });
  });

  group('wrapReduce', () {
    test('an action wrapReduce that returns St (sync) instead of Future throws '
        'a StoreException', () {
      final store = Store<int>(initialState: 0);
      final action = _SyncWrapReduceAction();

      expect(
        () => store.dispatch(action),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains('wrapReduce method should return `Future<St?>`'),
          ),
        ),
      );
      expect(store.state, 0);
      expect(action.status.isCompletedFailed, isTrue);
    });

    test('both the action wrapReduce and the global WrapReduce are applied '
        'when both exist', () async {
      final store = Store<int>(initialState: 0, wrapReduce: _AddWrapReduce(1));

      await store.dispatchAndWait(_AsyncWrapReduceAction(add: 10));

      // The reducer returns 1. Each wrapper adds its own amount.
      expect(store.state, 12);
    });

    test('the action wrapReduce wraps the global WrapReduce, which wraps the '
        'reducer', () async {
      final store = Store<int>(initialState: 0, wrapReduce: _AddWrapReduce(1));

      await store.dispatchAndWait(_AsyncWrapReduceAction(multiply: 10));

      // The global wrapper processes the reducer result first (1 + 1), then
      // the action wrapReduce processes that ((1 + 1) * 10).
      expect(store.state, 20);
    });

    test(
      'an action wrapReduce that returns a completed Future reports an '
      'error after the async gap, if assertUncompletedFuture is used',
      () async {
        final store = Store<int>(initialState: 0);

        final errors = await _collectAsyncErrors(() {
          store.dispatch(_CompletedFutureWrapReduceAction());
        });

        expect(store.state, 1, reason: 'The state is still applied.');
        expect(errors, hasLength(1));
        expect(
          errors.single.toString(),
          allOf(
            contains(
              'The reducer of action _CompletedFutureWrapReduceAction '
              'returned a completed Future',
            ),
            contains('This may result in state changes being lost'),
          ),
        );
      },
    );

    test(
      'an action wrapReduce that awaits does not report a completed Future',
      () async {
        final store = Store<int>(initialState: 0);

        final errors = await _collectAsyncErrors(
          () => store.dispatchAndWait(_AsyncWrapReduceAction(add: 0)),
        );

        expect(store.state, 1);
        expect(errors, isEmpty);
      },
    );

    test('a global WrapReduce that returns a FutureOr reducer makes the '
        'dispatch throw a StoreException', () {
      final store = Store<int>(
        initialState: 0,
        wrapReduce: _FutureOrWrapReduce(),
      );

      expect(
        () => store.dispatch(_AddAction(1)),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains('Do not return `FutureOr<St?>`'),
          ),
        ),
      );
      expect(store.state, 0);
    });

    test(
      'WrapReduce.wrapReduce throws a StoreException for a FutureOr reducer',
      () {
        final store = Store<int>(initialState: 0);
        FutureOr<int?> futureOrReducer() => 1;

        expect(
          () => _AddWrapReduce(1).wrapReduce(futureOrReducer, store),
          throwsA(
            isA<StoreException>().having(
              (e) => e.msg,
              'msg',
              startsWith('Reducer should return `St?` or `Future<St?>`.'),
            ),
          ),
        );
      },
    );

    test(
      'WrapReduce.wrapReduce returns the reducer unaltered when disabled',
      () {
        final store = Store<int>(initialState: 0);
        int? reducer() => 1;

        expect(_DisabledWrapReduce().wrapReduce(reducer, store), same(reducer));
      },
    );
  });
}

// ---------------------------------------------------------------------------

class _AddAction extends ReduxAction<int> {
  _AddAction(this.amount);

  final int amount;

  @override
  int reduce() => state + amount;
}

class _ThrowAction extends ReduxAction<int> {
  _ThrowAction(this.error);

  final Object error;

  @override
  int? reduce() => throw error;
}

class _AsyncThrowAction extends ReduxAction<int> {
  _AsyncThrowAction(this.error);

  final Object error;

  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    throw error;
  }
}

class _ThrowWithWrapErrorAction extends _ThrowAction {
  _ThrowWithWrapErrorAction(super.error);

  @override
  Object? wrapError(Object error, StackTrace stackTrace) => 'action-wrapped';
}

class _SyncWrapReduceAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;

  @override
  int? wrapReduce(Reducer<int> reduce) => 100;
}

class _AsyncWrapReduceAction extends ReduxAction<int> {
  _AsyncWrapReduceAction({this.add = 0, this.multiply = 1});

  final int add;
  final int multiply;

  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return state + 1;
  }

  @override
  Future<int?> wrapReduce(Reducer<int> reduce) async {
    final result = await reduce();
    return (result == null) ? null : result * multiply + add;
  }
}

class _CompletedFutureWrapReduceAction extends ReduxAction<int> {
  @override
  int reduce() {
    assertUncompletedFuture();
    return state + 1;
  }

  @override
  Future<int?> wrapReduce(Reducer<int> reduce) async {
    // No await: the returned Future is already completed.
    return reduce() as int?;
  }
}

class _RecordingStateObserver extends StateObserver<int> {
  final records =
      <
        ({
          ReduxAction<int> action,
          int prevState,
          int newState,
          Object? error,
          int dispatchCount,
        })
      >[];

  @override
  void observe(
    ReduxAction<int> action,
    int prevState,
    int newState,
    Object? error,
    int dispatchCount,
  ) {
    records.add((
      action: action,
      prevState: prevState,
      newState: newState,
      error: error,
      dispatchCount: dispatchCount,
    ));
  }
}

class _RecordingErrorObserver extends ErrorObserver<int> {
  _RecordingErrorObserver({required this.result});

  final bool result;
  final errors = <Object>[];
  final actions = <ReduxAction<int>>[];
  final stores = <Store<int>>[];

  @override
  bool observe(
    Object error,
    StackTrace stackTrace,
    ReduxAction<int> action,
    Store<int> store,
  ) {
    errors.add(error);
    actions.add(action);
    stores.add(store);
    return result;
  }
}

class _ThrowingErrorObserver extends ErrorObserver<int> {
  @override
  bool observe(
    Object error,
    StackTrace stackTrace,
    ReduxAction<int> action,
    Store<int> store,
  ) => throw 'observer-failure';
}

class _AppendGlobalWrapError extends GlobalWrapError<int> {
  @override
  Object? wrap(Object error, StackTrace stackTrace, ReduxAction<int> action) =>
      '$error+global-wrapped';
}

class _AddWrapReduce extends WrapReduce<int> {
  _AddWrapReduce(this.amount);

  final int amount;

  @override
  int process({required int oldState, required int newState}) =>
      newState + amount;
}

class _DisabledWrapReduce extends _AddWrapReduce {
  _DisabledWrapReduce() : super(1);

  @override
  bool ifShouldProcess() => false;
}

class _FutureOrWrapReduce extends WrapReduce<int> {
  @override
  int process({required int oldState, required int newState}) => newState;

  @override
  Reducer<int> wrapReduce(Reducer<int> reduce, Store<int> store) {
    FutureOr<int?> wrapped() => reduce();
    return wrapped;
  }
}
