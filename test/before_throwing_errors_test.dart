import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

/// This is meant to solve this issue:
/// - BEFORE() SWALLOWS REDUCER() ERRORS
///   https://github.com/marcglasberg/async_redux/issues/105
///
void main() {
  test('1).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(BeforeFutureOrAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(
      error,
      StoreException(
        "Before should return `void` or `Future<void>`. "
        "Do not return `FutureOr`.",
      ),
    );
  });

  test('1).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(SyncBeforeThrowsErrorAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, StoreException("ERROR 1"));
  });

  test('2).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(AsyncBeforeThrowsErrorAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, StoreException("ERROR 2"));
  });

  test('3).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(AsyncBeforeThrowsErrorAsyncAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, StoreException("ERROR B"));
  });

  test('4).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(SyncBeforeThrowsErrorWithWrapErrorAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, WrappedError(StoreException("ERROR 4")));
  });

  test('5).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(AsyncBeforeThrowsErrorWithWrapErrorAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, WrappedError(StoreException("ERROR 5")));
  });

  test('6).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(AsyncBeforeThrowsErrorAsyncWithWrapErrorAction());
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "");
    expect(error, WrappedError(StoreException("ERROR B")));
  });

  test('7).', () async {
    //
    Store<String> store = Store<String>(initialState: "");

    Object? error;

    try {
      await store.dispatch(
        WithBeforeAndReducerThatThrowsErrorWithWrapErrorAction(),
      );
    } catch (_error) {
      error = _error;
    }

    expect(store.state, "C");
    expect(error, WrappedError(StoreException("ERROR 7")));
  });
}

class BeforeFutureOrAction extends ReduxAction<String> {
  @override
  FutureOr<void> before() async {
    await Future.delayed(const Duration(milliseconds: 10));
  }

  @override
  String reduce() {
    return state + '0';
  }
}

class SyncBeforeThrowsErrorAction extends ReduxAction<String> {
  @override
  void before() {
    throw StoreException("ERROR 1");
  }

  @override
  String reduce() {
    return state + '1';
  }
}

class AsyncBeforeThrowsErrorAction extends ReduxAction<String> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 50));
    throw StoreException("ERROR 2");
  }

  @override
  String reduce() {
    return state + '2';
  }
}

class AsyncBeforeThrowsErrorAsyncAction extends ReduxAction<String> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 50));
    dispatch(BAction());
  }

  @override
  String reduce() {
    return state + '3';
  }
}

class BAction extends ReduxAction<String> {
  @override
  String reduce() {
    throw StoreException("ERROR B");
  }
}

class CAction extends ReduxAction<String> {
  @override
  String reduce() {
    return state + 'C';
  }
}

class SyncBeforeThrowsErrorWithWrapErrorAction extends ReduxAction<String> {
  @override
  void before() {
    throw StoreException("ERROR 4");
  }

  @override
  String reduce() {
    return state + '4';
  }

  @override
  Object? wrapError(Object error, StackTrace stackTrace) {
    return WrappedError(error);
  }
}

class AsyncBeforeThrowsErrorWithWrapErrorAction extends ReduxAction<String> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 50));
    throw StoreException("ERROR 5");
  }

  @override
  String reduce() {
    return state + '5';
  }

  @override
  Object? wrapError(Object error, StackTrace stackTrace) {
    return WrappedError(error);
  }
}

class AsyncBeforeThrowsErrorAsyncWithWrapErrorAction
    extends ReduxAction<String> {
  @override
  Future<void> before() async {
    await Future.delayed(const Duration(milliseconds: 50));
    dispatch(BAction());
  }

  @override
  String reduce() {
    return state + '6';
  }

  @override
  Object? wrapError(Object error, StackTrace stackTrace) => WrappedError(error);
}

class WithBeforeAndReducerThatThrowsErrorWithWrapErrorAction
    extends ReduxAction<String> {
  @override
  void before() => dispatch(CAction());

  @override
  Future<String> reduce() async {
    await Future.delayed(const Duration(milliseconds: 100));
    throw StoreException("ERROR 7");
  }

  @override
  Object? wrapError(Object error, StackTrace stackTrace) => WrappedError(error);
}

class WrappedError {
  final Object? error;

  WrappedError(this.error);

  @override
  String toString() {
    return 'WrappedError{error: $error | ${error.runtimeType}}';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WrappedError &&
          runtimeType == other.runtimeType &&
          error == other.error;

  @override
  int get hashCode => error.hashCode;
}
