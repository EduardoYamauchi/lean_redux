import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

/// Runs [body] in a guarded zone and returns the errors thrown asynchronously.
Future<List<Object>> _collectAsyncErrors(FutureOr<void> Function() body) {
  final errors = <Object>[];
  final done = Completer<List<Object>>();
  runZonedGuarded(() async {
    try {
      await body();
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      done.complete(errors);
    }
  }, (error, stackTrace) => errors.add(error));
  return done.future;
}

void main() {
  group('isWaiting', () {
    test(
      'with an action instance, is true only while that action runs',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AsyncAddAction(1);
        final otherInstance = _AsyncAddAction(1);

        expect(store.isWaiting(action), isFalse);
        final future = store.dispatchAndWait(action);

        expect(store.isWaiting(action), isTrue);
        expect(
          store.isWaiting(otherInstance),
          isFalse,
          reason: 'Only the exact action instance is considered.',
        );

        await future;
        expect(store.isWaiting(action), isFalse);
      },
    );

    test('a sync action is never waiting after dispatch', () {
      final store = Store<int>(initialState: 0);
      final action = _AddAction(1);
      store.dispatch(action);
      expect(store.isWaiting(action), isFalse);
      expect(store.isWaiting(_AddAction), isFalse);
    });

    test(
      'with a list, is true if any listed type or action is in progress',
      () async {
        final store = Store<int>(initialState: 0);
        final action = _AsyncAddAction(1);
        final notDispatched = _AsyncAddAction(2);

        expect(store.isWaiting([_AsyncAddAction, action]), isFalse);

        final future = store.dispatchAndWait(action);

        expect(store.isWaiting([_AddAction, _AsyncAddAction]), isTrue);
        expect(store.isWaiting([notDispatched, action]), isTrue);
        expect(store.isWaiting([_AddAction, notDispatched]), isFalse);
        expect(store.isWaiting(<Object>[]), isFalse);

        await future;
        expect(store.isWaiting([_AsyncAddAction, action]), isFalse);
      },
    );

    test('when waiting for a type, a subtype of that type is not considered '
        'waiting', () async {
      final store = Store<int>(initialState: 0);
      final future = store.dispatchAndWait(_AsyncAddSubtypeAction(1));
      expect(store.isWaiting([_AsyncAddAction]), isFalse);
      expect(store.isWaiting([_AsyncAddSubtypeAction]), isTrue);
      await future;
    });

    test('with a list containing an invalid item, returns based on the valid '
        'items and throws a StoreException after the async gap', () async {
      final store = Store<int>(initialState: 0);
      final action = _AsyncAddAction(1);
      final future = store.dispatchAndWait(action);

      bool? result;
      final errors = await _collectAsyncErrors(() {
        result = store.isWaiting([123, action]);
      });

      expect(result, isTrue);
      expect(errors, hasLength(1));
      expect(
        errors.single,
        isA<StoreException>().having(
          (e) => e.msg,
          'msg',
          startsWith("You can't do isWaiting(["),
        ),
      );
      await future;
    });

    test('with an object that is not an action, type or list, returns false '
        'and throws a StoreException after the async gap', () async {
      final store = Store<int>(initialState: 0);

      bool? result;
      final errors = await _collectAsyncErrors(() {
        result = store.isWaiting('not valid');
      });

      expect(result, isFalse);
      expect(errors, hasLength(1));
      expect(
        errors.single,
        isA<StoreException>().having(
          (e) => e.msg,
          'msg',
          startsWith("You can't do isWaiting(String)"),
        ),
      );
    });

    test('calling isWaiting makes the store notify onChange when the action '
        'starts and finishes, even with notify false', () async {
      final store = Store<int>(initialState: 0);
      final emitted = <int>[];
      final subscription = store.onChange.listen(emitted.add);

      expect(store.isWaiting(_AsyncAddAction(0)), isFalse);
      await store.dispatchAndWait(_AsyncAddAction(5), notify: false);
      await Future<void>.delayed(Duration.zero);

      // One notification when the action starts, and one when it ends.
      expect(emitted, [0, 5]);
      await subscription.cancel();
    });
  });

  group('exceptionFor and isFailed', () {
    test(
      'with a type, returns the UserException of the failed action type',
      () async {
        final store = Store<int>(initialState: 0);
        expect(store.isFailed(_FailAction), isFalse);

        await store.dispatchAndWait(_FailAction('boom'));

        expect(store.isFailed(_FailAction), isTrue);
        expect(store.exceptionFor(_FailAction)?.message, 'boom');
        expect(store.isFailed(_AsyncAddAction), isFalse);
      },
    );

    test(
      'an action that fails with a non UserException is not "failed"',
      () async {
        final store = Store<int>(
          initialState: 0,
          errorObserver: SwallowErrorObserver(),
        );
        await store.dispatchAndWait(_FailWithStateErrorAction());
        expect(store.isFailed(_FailWithStateErrorAction), isFalse);
        expect(store.exceptionFor(_FailWithStateErrorAction), isNull);
      },
    );

    test(
      'with a list whose first type failed, returns its exception',
      () async {
        final store = Store<int>(initialState: 0);
        await store.dispatchAndWait(_FailAction('first'));

        expect(
          store.exceptionFor([_FailAction, _AsyncAddAction])?.message,
          'first',
        );
        expect(store.isFailed([_FailAction]), isTrue);
        expect(store.exceptionFor(<Type>[]), isNull);
      },
    );

    test(
      'with a list, returns the exception of any listed type that failed',
      () async {
        final store = Store<int>(initialState: 0);
        await store.dispatchAndWait(_FailAction('second'));

        expect(store.isFailed([_AsyncAddAction, _FailAction]), isTrue);
        expect(
          store.exceptionFor([_AsyncAddAction, _FailAction])?.message,
          'second',
        );
      },
    );

    test('isFailed accepts an action instance, as documented', () async {
      final store = Store<int>(initialState: 0);
      final action = _FailAction('boom');
      await store.dispatchAndWait(action);

      final errors = await _collectAsyncErrors(() {
        expect(store.isFailed(action), isTrue);
      });
      expect(errors, isEmpty);
    });

    test('with a list containing an invalid item, returns null and throws a '
        'StoreException only after the async gap', () async {
      final store = Store<int>(initialState: 0);

      UserException? result = const UserException('placeholder');
      Object? syncError;
      final errors = await _collectAsyncErrors(() {
        try {
          result = store.exceptionFor(['invalid']);
        } catch (error) {
          syncError = error;
        }
      });

      expect(syncError, isNull);
      expect(result, isNull);
      expect(errors.single, isA<StoreException>());
    });

    test('with an invalid object, returns null and throws a StoreException '
        'after the async gap', () async {
      final store = Store<int>(initialState: 0);

      UserException? result = const UserException('placeholder');
      final errors = await _collectAsyncErrors(() {
        result = store.exceptionFor(42);
      });

      expect(result, isNull);
      expect(errors, hasLength(1));
      expect(
        errors.single,
        isA<StoreException>().having(
          (e) => e.msg,
          'msg',
          startsWith("You can't do exceptionFor(int)"),
        ),
      );
    });

    test('dispatching the action again clears its failed state', () async {
      final store = Store<int>(initialState: 0);
      await store.dispatchAndWait(_FailAction('boom'));
      expect(store.isFailed(_FailAction), isTrue);

      final future = store.dispatchAndWait(_FailAction('again'));
      expect(
        store.isFailed(_FailAction),
        isFalse,
        reason: 'Removed as soon as it is dispatched.',
      );
      await future;
      expect(store.exceptionFor(_FailAction)?.message, 'again');
    });
  });

  group('clearExceptionFor', () {
    test('with a type, clears it and notifies onChange', () async {
      final store = Store<int>(initialState: 0);
      await store.dispatchAndWait(_FailAction('boom'));
      expect(store.isFailed(_FailAction), isTrue);

      final emitted = <int>[];
      final subscription = store.onChange.listen(emitted.add);

      store.clearExceptionFor(_FailAction);
      await Future<void>.delayed(Duration.zero);

      expect(store.isFailed(_FailAction), isFalse);
      expect(emitted, [0]);

      // Clearing a type that did not fail does not notify.
      store.clearExceptionFor(_FailAction);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, [0]);
      await subscription.cancel();
    });

    test(
      'with a list of types, clears all of them and notifies onChange',
      () async {
        final store = Store<int>(initialState: 0);
        await store.dispatchAndWait(_FailAction('a'));
        await store.dispatchAndWait(_OtherFailAction('b'));
        expect(store.isFailed(_FailAction), isTrue);
        expect(store.isFailed(_OtherFailAction), isTrue);

        final emitted = <int>[];
        final subscription = store.onChange.listen(emitted.add);

        store.clearExceptionFor([_FailAction, _OtherFailAction]);
        await Future<void>.delayed(Duration.zero);

        expect(store.isFailed(_FailAction), isFalse);
        expect(store.isFailed(_OtherFailAction), isFalse);
        expect(emitted, [0]);
        await subscription.cancel();
      },
    );

    test('with a list containing an invalid item, clears the valid types and '
        'throws a StoreException after the async gap', () async {
      final store = Store<int>(initialState: 0);
      await store.dispatchAndWait(_FailAction('a'));

      final errors = await _collectAsyncErrors(() {
        store.clearExceptionFor([_FailAction, 'invalid']);
      });

      expect(store.isFailed(_FailAction), isFalse);
      expect(errors, hasLength(1));
      expect(
        errors.single,
        isA<StoreException>().having(
          (e) => e.msg,
          'msg',
          startsWith("You can't clearExceptionFor(["),
        ),
      );
    });

    test(
      'with an invalid object, throws a StoreException after the async gap',
      () async {
        final store = Store<int>(initialState: 0);
        await store.dispatchAndWait(_FailAction('a'));

        final errors = await _collectAsyncErrors(() {
          store.clearExceptionFor(3.5);
        });

        expect(
          store.isFailed(_FailAction),
          isTrue,
          reason: 'Nothing was cleared.',
        );
        expect(errors, hasLength(1));
        expect(
          errors.single,
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            startsWith("You can't clearExceptionFor(double)"),
          ),
        );
      },
    );
  });
}

class _AddAction extends ReduxAction<int> {
  _AddAction(this.amount);

  final int amount;

  @override
  int reduce() => state + amount;
}

class _AsyncAddAction extends ReduxAction<int> {
  _AsyncAddAction(this.amount);

  final int amount;

  @override
  Future<int> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return state + amount;
  }
}

class _AsyncAddSubtypeAction extends _AsyncAddAction {
  _AsyncAddSubtypeAction(super.amount);
}

class _FailAction extends ReduxAction<int> {
  _FailAction(this.message);

  final String message;

  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    throw UserException(message);
  }
}

class _OtherFailAction extends _FailAction {
  _OtherFailAction(super.message);
}

class _FailWithStateErrorAction extends ReduxAction<int> {
  @override
  Future<int?> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    throw StateError('not a user exception');
  }
}
