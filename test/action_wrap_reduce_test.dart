import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  test('action.isSync', () async {
    expect(IncrementReduceSyncNoBeforeNoWrapAction().isSync(), isTrue);
    expect(IncrementReduceAsyncNoBeforeNoWrapAction().isSync(), isFalse);

    expect(IncrementReduceSyncBeforeSyncNoWrapAction().isSync(), isTrue);
    expect(IncrementReduceSyncBeforeAsyncNoWrapAction().isSync(), isFalse);

    expect(IncrementReduceSyncNoBeforeWrapSyncAction().isSync(), isTrue);
    expect(IncrementReduceSyncNoBeforeWrapSync2Action().isSync(), isTrue);
    expect(IncrementReduceSyncNoBeforeWrapSync3Action().isSync(), isTrue);

    expect(IncrementReduceSyncNoBeforeWrapAsyncAction().isSync(), isFalse);
    expect(IncrementReduceSyncNoBeforeWrapAsync2Action().isSync(), isFalse);
    expect(IncrementReduceSyncNoBeforeWrapAsync3Action().isSync(), isFalse);
  });
}

class State {
  final int count;

  State(this.count);
}

class IncrementReduceSyncNoBeforeNoWrapAction extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);
}

class IncrementReduceAsyncNoBeforeNoWrapAction extends ReduxAction<State> {
  @override
  Future<State> reduce() async {
    return State(state.count + 1);
  }
}

class IncrementReduceSyncBeforeSyncNoWrapAction extends ReduxAction<State> {
  @override
  void before() {}

  @override
  State reduce() => State(state.count + 1);
}

class IncrementReduceSyncBeforeAsyncNoWrapAction extends ReduxAction<State> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 1));
  }

  @override
  State reduce() => State(state.count + 1);
}

class IncrementReduceSyncNoBeforeWrapSyncAction extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  State? wrapReduce(Reducer<State> reduce) {
    return reduce() as State?;
  }
}

class IncrementReduceSyncNoBeforeWrapSync2Action extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  State wrapReduce(Reducer<State> reduce) {
    return reduce() as State;
  }
}

class IncrementReduceSyncNoBeforeWrapSync3Action extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  State wrapReduce(Reducer<State> reduce) {
    return reduce() as State;
  }
}

class IncrementReduceSyncNoBeforeWrapAsyncAction extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  Future<State?> wrapReduce(Reducer<State> reduce) async {
    await microtask;
    return reduce();
  }
}

class IncrementReduceSyncNoBeforeWrapAsync2Action extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  Future<State> wrapReduce(Reducer<State> reduce) async {
    return reduce() as Future<State>;
  }
}

class IncrementReduceSyncNoBeforeWrapAsync3Action extends ReduxAction<State> {
  @override
  State reduce() => State(state.count + 1);

  @override
  Future<State> wrapReduce(Reducer<State> reduce) async {
    return reduce() as Future<State>;
  }
}
