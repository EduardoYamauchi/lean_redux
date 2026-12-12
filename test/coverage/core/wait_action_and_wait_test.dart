import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

void main() {
  group('WaitAction default reducer', () {
    test('adds and removes flags in a state with a copy method', () {
      final store = Store<_CopyState>(initialState: _CopyState(Wait()));

      store.dispatchSync(WaitAction.add('flag', ref: 1));
      expect(store.state.wait.isWaiting('flag', ref: 1), isTrue);

      store.dispatchSync(WaitAction.remove('flag', ref: 1));
      expect(store.state.wait.isWaitingAny, isFalse);
    });

    test('throws an AssertionError if the state has no copy, rebuild or '
        'copyWith method', () {
      final store = Store<_IncompatibleState>(
        initialState: _IncompatibleState(Wait()),
      );

      expect(
        () => store.dispatchSync(WaitAction.add('flag')),
        throwsA(
          isA<AssertionError>().having(
            (e) => e.message,
            'message',
            'The store state is not compatible with WaitAction.',
          ),
        ),
      );
      expect(store.state.wait.isWaitingAny, isFalse);
    });
  });

  group('WaitAction with delay', () {
    late WaitReducer originalReducer;

    setUp(() => originalReducer = WaitAction.reducer);
    tearDown(() => WaitAction.reducer = originalReducer);

    test('does not change the state when dispatched, and calls the reducer '
        'only after the delay', () async {
      final calls = <String>[];
      WaitAction.reducer = (state, operation, flag, ref) {
        calls.add('${operation.name}($flag, $ref)');
        return state;
      };
      final store = Store<_CopyState>(initialState: _CopyState(Wait()));
      final initialState = store.state;

      final status = store.dispatchSync(
        WaitAction.add('flag', ref: 7, delay: const Duration(milliseconds: 20)),
      );

      expect(status.isCompletedOk, isTrue);
      expect(store.state, same(initialState));
      expect(calls, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(calls, ['add(flag, 7)']);
    });

    test('adds the flag to the store state after the delay', () async {
      final store = Store<_CopyState>(initialState: _CopyState(Wait()));

      store.dispatchSync(
        WaitAction.add('flag', delay: const Duration(milliseconds: 20)),
      );
      expect(store.state.wait.isWaiting('flag'), isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(store.state.wait.isWaiting('flag'), isTrue);
    });
  });

  group('WaitAction.toString', () {
    test('shows the operation, flag and ref', () {
      expect(
        WaitAction<int>.add('flag', ref: 123).toString(),
        'WaitAction.add(flag: flag, ref: 123)',
      );
      expect(
        WaitAction<int>.remove('flag').toString(),
        'WaitAction.remove(flag: flag, ref: null)',
      );
      expect(
        WaitAction<int>.clear().toString(),
        'WaitAction.clear(flag: null, ref: null)',
      );
    });

    test('limits long flags and refs to 50 characters, with an ellipsis', () {
      final long = 'x' * 60;
      final exactly50 = 'y' * 50;

      expect(
        WaitAction<int>.add(long, ref: exactly50).toString(),
        'WaitAction.add(flag: ${'x' * 49}…, ref: $exactly50)',
      );
    });
  });

  group('Wait.clearWhere', () {
    test('removes, in place, the flags for which the test returns true', () {
      final wait = Wait()
          .add(flag: 'a', ref: 1)
          .add(flag: 'a', ref: 2)
          .add(flag: 'b')
          .add(flag: 'c', ref: 3);
      final seen = <Object?, Set<Object?>>{};

      wait.clearWhere((flag, refs) {
        seen[flag] = Set.of(refs);
        return flag == 'a' || refs.contains(3);
      });

      expect(seen, {
        'a': {1, 2},
        'b': {null},
        'c': {3},
      });
      expect(wait.isWaiting('a'), isFalse);
      expect(wait.isWaiting('c'), isFalse);
      expect(wait.isWaiting('b'), isTrue);
    });
  });
}

class _CopyState {
  _CopyState(this.wait);

  final Wait wait;

  _CopyState copy({Wait? wait}) => _CopyState(wait ?? this.wait);
}

class _IncompatibleState {
  _IncompatibleState(this.wait);

  final Wait wait;
}
