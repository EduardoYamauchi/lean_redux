import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

class IncAction extends ReduxAction<int> {
  IncAction([this.amount = 1]);

  final int amount;

  @override
  int reduce() => state + amount;
}

class AsyncIncAction extends ReduxAction<int> {
  @override
  Future<int> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return state + 1;
  }
}

class DoubleAction extends ReduxAction<int> {
  @override
  int reduce() => state * 2;
}

void main() {
  group('MockStore.dispatchSync', () {
    test('A null mock disables the action, and the state does not change.', () {
      final store = MockStore<int>(initialState: 5, mocks: {IncAction: null});

      final status = store.dispatchSync(IncAction());

      expect(store.state, 5);
      expect(status.isDispatched, isFalse);
      expect(status.isCompleted, isFalse);
      expect(store.dispatchCount, 0);
    });

    test(
      'A ReduxAction mock is dispatched instead of the original action.',
      () {
        final store = MockStore<int>(
          initialState: 5,
          mocks: {IncAction: DoubleAction()},
        );

        final status = store.dispatchSync(IncAction());

        expect(store.state, 10);
        expect(status.isCompletedOk, isTrue);
      },
    );

    test('Actions without a mock run normally.', () {
      final store = MockStore<int>(
        initialState: 5,
        mocks: {DoubleAction: null},
      );

      store.dispatchSync(IncAction(3));

      expect(store.state, 8);
    });
  });

  group('MockStore.dispatchAndWait', () {
    test(
      'A null mock disables the action, and the state does not change.',
      () async {
        final store = MockStore<int>(
          initialState: 5,
          mocks: {AsyncIncAction: null},
        );

        final status = await store.dispatchAndWait(AsyncIncAction());

        expect(store.state, 5);
        expect(status.isDispatched, isFalse);
        expect(store.dispatchCount, 0);
      },
    );

    test(
      'A ReduxAction mock is dispatched instead of the original action.',
      () async {
        final store = MockStore<int>(
          initialState: 5,
          mocks: {AsyncIncAction: DoubleAction()},
        );

        final status = await store.dispatchAndWait(AsyncIncAction());

        expect(store.state, 10);
        expect(status.isCompletedOk, isTrue);
      },
    );

    test('An async function mock changes the state, '
        'and receives the original action and the current state.', () async {
      ReduxAction<int>? receivedAction;
      int? receivedState;

      final store = MockStore<int>(initialState: 5).addMock(IncAction, (
        ReduxAction<int> action,
        int state,
      ) async {
        receivedAction = action;
        receivedState = state;
        await Future<void>.delayed(const Duration(milliseconds: 1));
        return state + (action as IncAction).amount * 100;
      });

      final action = IncAction(2);
      final status = await store.dispatchAndWait(action);

      expect(store.state, 205);
      expect(status.isCompletedOk, isTrue);
      expect(receivedAction, same(action));
      expect(receivedState, 5);
    });
  });

  group('MockStore.clearMocks', () {
    test('Removes all mocks, so the original actions run again.', () async {
      final store = MockStore<int>(
        initialState: 1,
        mocks: {IncAction: null, DoubleAction: IncAction(100)},
      );

      store.dispatchSync(IncAction());
      store.dispatchSync(DoubleAction());
      expect(store.state, 101);

      final result = store.clearMocks();

      expect(result, same(store));
      expect(store.mocks, isNull);

      store.dispatchSync(IncAction());
      await store.dispatchAndWait(DoubleAction());
      expect(store.state, 204);
    });
  });
}
