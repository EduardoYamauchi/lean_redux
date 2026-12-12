import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

@immutable
class AppState {
  final String text;

  AppState(this.text);
}

class MyAction extends ReduxAction<AppState> {
  int value;

  MyAction(this.value);

  @override
  AppState reduce() => AppState(state.text + value.toString());
}

class My1Action extends MyAction {
  My1Action() : super(1);
}

class My2Action extends MyAction {
  My2Action() : super(2);
}

class My3Action extends MyAction {
  My3Action() : super(3);
}

class My4Action extends MyAction {
  My4Action() : super(4);
}

class My5Action extends MyAction {
  My5Action() : super(5);
}

class MyMockAction extends MockAction<AppState> {
  @override
  AppState reduce() =>
      AppState(state.text + '[' + (action as MyAction).value.toString() + ']');
}

void main() {
  StoreTester<AppState> createMockStoreTester() {
    var store = MockStore<AppState>(initialState: AppState("0"));
    return StoreTester.from(store);
  }

  test('Store: mock a single sync action.', () async {
    var store = MockStore<AppState>(initialState: AppState("0"));
    expect(store.state.text, "0");
    store.dispatch(My1Action());
    expect(store.state.text, "01");

    // With mock:
    store = MockStore<AppState>(initialState: AppState("0"));
    expect(store.state.text, "0");
    store.addMock(
      My1Action,
      (ReduxAction<AppState> action, AppState state) =>
          AppState(state.text + 'A'),
    );
    store.dispatch(My1Action());
    expect(store.state.text, "0A");
  });

  test('StoreTester: mock a single sync action.', () async {
    // Without mock:
    var storeTester = createMockStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(My1Action());
    expect(storeTester.state.text, "01");

    // With mock:
    storeTester = createMockStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.addMock(
      My1Action,
      (ReduxAction<AppState> action, AppState state) =>
          AppState(state.text + 'A'),
    );
    storeTester.dispatch(My1Action());
    expect(storeTester.state.text, "0A");
  });

  test('Store: mock sync actions in different ways.', () async {
    // Without mock:
    var store = MockStore<AppState>(initialState: AppState("0"));
    expect(store.state.text, "0");
    store.dispatch(My1Action());
    store.dispatch(My2Action());
    store.dispatch(My3Action());
    store.dispatch(My4Action());
    store.dispatch(My5Action());
    expect(store.state.text, "012345");

    // With mock:
    store = MockStore<AppState>(initialState: AppState("0"));
    expect(store.state.text, "0");
    store.addMocks({
      /// 1) `null` to disable dispatching the action of a certain type.
      My1Action: null,

      /// 2) A `MockAction<St>` instance to dispatch that action instead,
      /// and provide the original action as a getter to the mocked action.
      My2Action: MyMockAction(),

      /// 3) A `ReduxAction<St>` instance to dispatch that mocked action instead.
      My3Action: MyAction(7),

      /// 4) `ReduxAction<St> Function(ReduxAction<St>)` to create a mock
      /// from the original action,
      My4Action: (ReduxAction<AppState> action) =>
          MyAction((action as MyAction).value + 4),

      /// 5) `St Function(ReduxAction<St>, St)` to modify the state directly.
      My5Action: (ReduxAction<AppState> action, AppState state) =>
          AppState(state.text + '|' + (action as MyAction).value.toString()),
    });
    store.dispatch(My1Action());
    store.dispatch(My2Action());
    store.dispatch(My3Action());
    store.dispatch(My4Action());
    store.dispatch(My5Action());
    expect(store.state.text, "0[2]78|5");
  });

  test("Mock can't be of invalid type.", () async {
    var store = MockStore<AppState>(initialState: AppState("0"));
    expect(store.state.text, "0");
    store.addMocks({My1Action: 123});

    Object? error;
    try {
      store.dispatch(My1Action());
    } catch (_error) {
      error = _error;
    }

    expect(error, isNotNull);
    expect(error, const TypeMatcher<StoreException>());

    expect(
      error.toString(),
      "Action of type `My1Action` can't be mocked by a mock of type `int`.\n"
      "Valid mock types are:\n"
      "`null`\n"
      "`MockAction<St>`\n"
      "`ReduxAction<St>`\n"
      "`ReduxAction<St> Function(ReduxAction<St>)`\n"
      "`St Function(ReduxAction<St>, St)`\n",
    );
  });
}
