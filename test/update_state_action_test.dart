import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

// UpdateStateAction works out whether it is sync from its own instance, in its
// constructor, instead of by type. These tests check that the answer is the
// same as for any other action, also for subclasses that change it.
void main() {
  test('UpdateStateAction is sync, and updates the state right away.', () {
    final store = Store<int>(initialState: 1);

    final action = UpdateStateAction<int>(5);
    expect(action.isSync(), isTrue);
    store.dispatch(action);
    expect(store.state, 5);

    final withReducer = UpdateStateAction<int>.withReducer(
      (state) => state * 2,
    );
    expect(withReducer.isSync(), isTrue);
    store.dispatch(withReducer);
    expect(store.state, 10);
  });

  test(
    'A subclass with an async before is async, like any other action.',
    () async {
      final store = Store<int>(initialState: 1);

      final action = AsyncBeforeUpdateAction(7);
      expect(action.isSync(), isFalse);

      final future = store.dispatchAndWait(action);
      expect(store.state, 1);
      expect(store.isWaiting(AsyncBeforeUpdateAction), isTrue);

      await future;
      expect(store.state, 7);
      expect(store.isWaiting(AsyncBeforeUpdateAction), isFalse);
    },
  );

  test('A subclass with an async wrapReduce is async.', () async {
    final store = Store<int>(initialState: 1);

    final action = AsyncWrapUpdateAction(9);
    expect(action.isSync(), isFalse);

    await store.dispatchAndWait(action);
    expect(store.state, 9);
  });

  test(
    'Many UpdateStateActions of different state types keep their shapes.',
    () {
      final ints = Store<int>(initialState: 0);
      final strings = Store<String>(initialState: '');

      for (var i = 1; i <= 3; i++) {
        ints.dispatch(UpdateStateAction<int>.withReducer((s) => s + 1));
        strings.dispatch(UpdateStateAction<String>.withReducer((s) => '$s$i'));
      }
      expect(ints.state, 3);
      expect(strings.state, '123');
    },
  );
}

class AsyncBeforeUpdateAction extends UpdateStateAction<int> {
  AsyncBeforeUpdateAction(int value) : super.withReducer((_) => value);

  @override
  Future<void> before() async {
    await Future<void>.value();
  }
}

class AsyncWrapUpdateAction extends UpdateStateAction<int> {
  AsyncWrapUpdateAction(int value) : super.withReducer((_) => value);

  @override
  Future<int?> wrapReduce(Reducer<int> reduce) async {
    await Future<void>.value();
    return reduce();
  }
}
