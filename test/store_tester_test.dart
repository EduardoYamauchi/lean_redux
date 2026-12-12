import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

@immutable
class AppState {
  final String text;

  AppState(this.text);

  AppState.add(AppState state, String text) : text = state.text + "," + text;
}

class Test1Action extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState.add(state, "1");
}

class Test2Action extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState.add(state, "2");
}

class Test3Action extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState.add(state, "3");
}

class Test3bAction extends ReduxAction<AppState> {
  @override
  AppState reduce() {
    dispatch(Test4Action());
    return AppState.add(state, "3b");
  }
}

class Test4Action extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState.add(state, "4");
}

class Test5Action extends ReduxAction<AppState> {
  @override
  AppState reduce() => AppState.add(state, "5");
}

class Test6Action extends ReduxAction<AppState> {
  @override
  AppState reduce() {
    dispatch(Test1Action());
    dispatch(Test2Action());
    dispatch(Test3Action());
    return AppState.add(state, "6");
  }
}

class Test6bAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test1Action());
    await Future.delayed(const Duration(milliseconds: 10));
    dispatch(Test2Action());
    dispatch(Test3Action());
    return AppState.add(state, "6b");
  }
}

class Test6cAction extends ReduxAction<AppState> {
  @override
  AppState reduce() {
    dispatch(Test1Action());
    dispatch(Test2Action());
    dispatch(Test3bAction());
    return AppState.add(state, "6c");
  }
}

class Test7Action extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test4Action());
    dispatch(Test6Action());
    dispatch(Test2Action());
    dispatch(Test5Action());
    return AppState.add(state, "7");
  }
}

class Test7bAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test4Action());
    dispatch(Test6bAction());
    dispatch(Test2Action());
    dispatch(Test5Action());
    return AppState.add(state, "7b");
  }
}

class Test8Action extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await Future.delayed(const Duration(milliseconds: 50));
    dispatch(Test2Action());
    return AppState.add(state, "8");
  }
}

class Test9Action extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await Future.delayed(const Duration(milliseconds: 100));
    return AppState.add(state, "9");
  }
}

class Test10aAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test1Action());
    dispatch(Test2Action());
    dispatch(Test11aAction());
    dispatch(Test3Action());
    return AppState.add(state, "10");
  }
}

class Test10bAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test1Action());
    dispatch(Test2Action());
    await dispatch(Test11bAction());
    dispatch(Test3Action());
    return AppState.add(state, "10");
  }
}

class Test10cAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    dispatch(Test1Action());
    dispatch(Test2Action());
    dispatch(Test11bAction());
    dispatch(Test3Action());
    return AppState.add(state, "10");
  }
}

class Test11aAction extends ReduxAction<AppState> {
  @override
  AppState reduce() {
    throw const UserException("Hello!");
  }
}

class Test11bAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    throw const UserException("Hello!");
  }
}

class Test12Action extends ReduxAction<AppState> {
  @override
  AppState reduce() {
    dispatch(Test13Action());
    return AppState.add(state, "12");
  }
}

class Test13Action extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await Future.delayed(const Duration(milliseconds: 1));
    return AppState.add(state, "13");
  }
}

void main() {
  StoreTester<AppState> createStoreTester() {
    var store = Store<AppState>(initialState: AppState("0"));
    return StoreTester.from(store);
  }

  test(
    'Dispatch multiple actions but only issue a single change event.',
    () async {
      var storeTester = createStoreTester();
      expect(storeTester.state.text, "0");

      int invocations = 0;

      storeTester.store.onChange.listen((event) {
        invocations += 1;
      });

      await storeTester.dispatch(Test1Action());
      await storeTester.dispatch(Test2Action());
      await storeTester.dispatch(Test3Action());
      await storeTester.dispatch(Test4Action());

      expect(invocations, 4);
      expect(storeTester.state.text, "0,1,2,3,4");

      storeTester = createStoreTester();
      expect(storeTester.state.text, "0");

      invocations = 0;

      storeTester.store.onChange.listen((event) {
        invocations += 1;
      });

      await storeTester.dispatch(Test1Action(), notify: false);
      await storeTester.dispatch(Test2Action(), notify: false);
      await storeTester.dispatch(Test3Action(), notify: false);
      await storeTester.dispatch(Test4Action(), notify: true);

      expect(invocations, 1);
      expect(storeTester.state.text, "0,1,2,3,4");
    },
  );

  test('Dispatch some actions and wait until some condition is met. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    var condition = (TestInfo<AppState?>? info) => info!.state!.text == "0,1,2";
    TestInfo<AppState?> info1 = await (storeTester.waitConditionGetLast(
      condition,
    ));
    expect(info1.state!.text, "0,1,2");
    expect(info1.ini, false);

    TestInfo<AppState?> info2 = await (storeTester.waitConditionGetLast(
      (info) => info.state.text == "0,1,2,3,4",
    ));
    expect(info2.state!.text, "0,1,2,3,4");
    expect(info2.ini, false);
  });

  test('Dispatch some actions and wait until some condition is met. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    var condition = (TestInfo<AppState?>? info) =>
        info!.state!.text == "0,1,2" && info.ini;
    TestInfo<AppState?> info1 = await (storeTester.waitConditionGetLast(
      condition,
      ignoreIni: false,
    ));
    expect(info1.state!.text, "0,1,2");
    expect(info1.ini, true);

    TestInfo<AppState?> info2 = await (storeTester.waitConditionGetLast(
      (info) => info.state.text == "0,1,2,3,4" && !info.ini,
      ignoreIni: false,
    ));
    expect(info2.state!.text, "0,1,2,3,4");
    expect(info2.ini, false);
  });

  test('Dispatch some actions and wait until some condition is met. '
      'Get all of the intermediary states (END only).', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfoList<AppState?> infos = await storeTester.waitCondition(
      (info) => info.state.text == "0,1,2",
    );

    expect(infos.length, 2);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(0).ini, false);
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(1).ini, false);

    infos = await storeTester.waitCondition(
      (info) => info.state.text == "0,1,2,3,4",
    );
    expect(infos.length, 2);
    expect(infos.getIndex(0).state!.text, "0,1,2,3");
    expect(infos.getIndex(0).ini, false);
    expect(infos.getIndex(1).state!.text, "0,1,2,3,4");
    expect(infos.getIndex(1).ini, false);
  });

  test('Dispatch some actions and wait until some condition is met. '
      'Get all of the intermediary states, '
      'including INI and END.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfoList<AppState?> infos = await storeTester.waitCondition(
      (info) => info.state.text == "0,1,2",
      ignoreIni: false,
    );
    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0");
    expect(infos.getIndex(0).ini, true);
    expect(infos.getIndex(1).state!.text, "0,1");
    expect(infos.getIndex(1).ini, false);
    expect(infos.getIndex(2).state!.text, "0,1");
    expect(infos.getIndex(2).ini, true);
    expect(infos.getIndex(3).state!.text, "0,1,2");
    expect(infos.getIndex(3).ini, false);

    infos = await storeTester.waitCondition(
      (info) => info.state.text == "0,1,2,3,4",
      ignoreIni: false,
    );
    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0,1,2");
    expect(infos.getIndex(0).ini, true);
    expect(infos.getIndex(1).state!.text, "0,1,2,3");
    expect(infos.getIndex(1).ini, false);
    expect(infos.getIndex(2).state!.text, "0,1,2,3");
    expect(infos.getIndex(2).ini, true);
    expect(infos.getIndex(3).state!.text, "0,1,2,3,4");
    expect(infos.getIndex(3).ini, false);
  });

  test('Dispatch some action and wait for it. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    TestInfo<AppState?> info = await (storeTester.wait(Test1Action));
    expect(info.state!.text, "0,1");
    expect(info.errors, isEmpty);
  });

  test('Dispatch some action and wait for a different one. '
      'Gets an error.', () async {
    var storeTester = createStoreTester();

    storeTester.dispatch(Test1Action());

    // await storeTester.wait(Test2Action);

    await storeTester.wait(Test2Action).then(
      (_) {
        throw AssertionError();
        return null; // ignore: dead_code
      },
      onError: expectAsync1((Object error) {
        expect(error, const TypeMatcher<StoreException>());
        expect(
          error.toString(),
          'Got this unexpected action: Test1Action INI.\n'
          'Was expecting: Test2Action INI.\n'
          'obtainedIni: [Test1Action]\n'
          'ignoredIni: []',
        );
      }),
    );
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    TestInfo<AppState?> info = await (storeTester.waitAllGetLast([
      Test1Action,
      Test2Action,
      Test3Action,
    ]));
    expect(info.state!.text, "0,1,2,3");
    expect(info.errors, isEmpty);
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test6Action will dispatch actions 1, 2 and 3, and only then it will finish.
    storeTester.dispatch(Test6Action());

    TestInfo<AppState?> info = await (storeTester.waitAllGetLast([
      Test6Action,
      Test1Action,
      Test2Action,
      Test3Action,
    ]));
    expect(info.state!.text, "0,1,2,3,6");
    expect(info.errors, isEmpty);
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Gets an error because they are not in order.', () async {
    var storeTester = createStoreTester();

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test2Action());

    await storeTester
        .waitAllGetLast([Test1Action, Test2Action, Test3Action])
        .then(
          (_) {
            throw AssertionError();
            return null; // ignore: dead_code
          },
          onError: expectAsync1((Object error) {
            expect(error, const TypeMatcher<StoreException>());
            expect(
              error.toString(),
              'Got this unexpected action: Test3Action INI.\n'
              'Was expecting: Test2Action INI.\n'
              'obtainedIni: [Test1Action, Test3Action]\n'
              'ignoredIni: []',
            );
          }),
        );
  });

  test(
    'Dispatch a few actions and wait for all of them, in order. '
    'Gets an error because a different one was dispatched in the middle.',
    () async {
      var storeTester = createStoreTester();

      storeTester.dispatch(Test1Action());
      storeTester.dispatch(Test2Action());
      storeTester.dispatch(Test4Action());
      storeTester.dispatch(Test3Action());

      await storeTester
          .waitAllGetLast([Test1Action, Test2Action, Test3Action])
          .then(
            (_) {
              throw AssertionError();
              return null; // ignore: dead_code
            },
            onError: expectAsync1((Object error) {
              expect(error, const TypeMatcher<StoreException>());
              expect(
                error.toString(),
                'Got this unexpected action: Test4Action INI.\n'
                'Was expecting: Test3Action INI.\n'
                'obtainedIni: [Test1Action, Test2Action, Test4Action]\n'
                'ignoredIni: []',
              );
            }),
          );
    },
  );

  test('Dispatch a few actions and wait until one of them is dispatched, '
      'ignoring the others.'
      'Get the end state after this action.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfo<AppState?> info = await storeTester.waitUntil(Test3Action);
    expect(info.state!.text, "0,1,2,3");
    expect(info.errors, isEmpty);
  });

  test('Dispatch a few actions and wait until all of them finish, '
      'ignoring the others.'
      'Get the end state after all actions finish.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfo<AppState?> info = await storeTester.waitUntilAllGetLast([
      Test3Action,
      Test2Action,
    ]);
    expect(info.state!.text, "0,1,2,1,3");
    expect(info.errors, isEmpty);
  });

  test('Dispatch a few actions and wait until all of them finish, '
      'ignoring the others.'
      'Get all states until all actions finish.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfoList<AppState?> infos = await storeTester.waitUntilAll([
      Test3Action,
      Test2Action,
    ]);

    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(2).state!.text, "0,1,2,1");
    expect(infos.getIndex(3).state!.text, "0,1,2,1,3");
  });

  test('Wait until some action that is never dispatched.'
      'Should timeout.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test4Action());

    await storeTester.waitUntil(Test3Action, timeoutInSeconds: 1).then(
      (_) {
        throw AssertionError();
        return null; // ignore: dead_code
      },
      onError: expectAsync1((Object error) {
        expect(error, const TypeMatcher<StoreException>());
        expect(error.toString(), "Timeout.");
      }),
    );
  });

  test(
    'Dispatch a few actions and wait until one specific action instance is dispatched, '
    'ignoring the others.'
    'Get the end state after this action.',
    () async {
      var storeTester = createStoreTester();
      expect(storeTester.state.text, "0");

      storeTester.dispatch(Test1Action());
      storeTester.dispatch(Test2Action());
      var action3 = Test3Action();
      storeTester.dispatch(action3);
      storeTester.dispatch(Test4Action());

      TestInfo<AppState?> info = await storeTester.waitUntilAction(action3);
      expect(info.state!.text, "0,1,2,3");
      expect(info.errors, isEmpty);
    },
  );

  test('Wait until some action that is never dispatched.'
      'Should timeout.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test4Action());

    await storeTester.waitUntilAction(Test3Action(), timeoutInSeconds: 1).then(
      (_) {
        throw AssertionError();
        return null; // ignore: dead_code
      },
      onError: expectAsync1((Object error) {
        expect(error, const TypeMatcher<StoreException>());
        expect(error.toString(), "Timeout.");
      }),
    );
  });

  test('Dispatch a few actions and wait for all of them, in ANY order. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    TestInfo<AppState?> info = await (storeTester.waitAllUnorderedGetLast([
      Test3Action,
      Test1Action,
      Test2Action,
    ]));
    expect(info.state!.text, "0,1,2,3");
    expect(info.errors, isEmpty);
  });

  test(
    'Dispatch a few actions and wait for all of them, in ANY order. '
    'Gets an error because there is a different one in the middle.',
    () async {
      var storeTester = createStoreTester();

      storeTester.dispatch(Test1Action());
      storeTester.dispatch(Test2Action());
      storeTester.dispatch(Test4Action());
      storeTester.dispatch(Test3Action());

      await storeTester
          .waitAllUnorderedGetLast([Test1Action, Test2Action, Test3Action])
          .then(
            (_) {
              throw AssertionError();
              return null; // ignore: dead_code
            },
            onError: expectAsync1((Object error) {
              expect(error, const TypeMatcher<StoreException>());
              expect(
                error.toString(),
                "Unexpected action was dispatched: Test4Action INI.",
              );
            }),
          );
    },
  );

  test('Dispatch a few actions and wait for all of them, in order. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    TestInfoList<AppState?> infos = await storeTester.waitAll([
      Test1Action,
      Test2Action,
      Test3Action,
    ]);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(2).state!.text, "0,1,2,3");
    expect(infos.getIndex(0).errors, isEmpty);
    expect(infos.getIndex(1).errors, isEmpty);
    expect(infos.getIndex(2).errors, isEmpty);
  });

  test('Dispatch a few actions and wait for all of them, in ANY order. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    TestInfoList<AppState?> infos = await storeTester.waitAllUnordered([
      Test1Action,
      Test2Action,
      Test3Action,
      Test2Action,
    ], timeoutInSeconds: 1);

    // The states are indexed by order of dispatching
    // (doesn't matter the order we were expecting them).
    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(2).state!.text, "0,1,2,2");
    expect(infos.getIndex(3).state!.text, "0,1,2,2,3");
    expect(infos.getIndex(0).errors, isEmpty);
    expect(infos.getIndex(1).errors, isEmpty);
    expect(infos.getIndex(2).errors, isEmpty);
    expect(infos.getIndex(3).errors, isEmpty);

    // Can get first and last.
    expect(infos.first.state!.text, "0,1");
    expect(infos.last.state!.text, "0,1,2,2,3");

    // Number of infos.
    expect(infos.length, 4);
    expect(infos.isEmpty, false);
    expect(infos.isNotEmpty, true);

    // It's usually better to get them by type, not order.
    expect(infos[Test1Action]!.state!.text, "0,1");
    expect(infos[Test2Action]!.state!.text, "0,1,2");
    expect(infos[Test3Action]!.state!.text, "0,1,2,2,3");

    // Operator [] is the same as get().
    expect(infos.get(Test1Action)!.state!.text, "0,1");
    expect(infos.get(Test2Action)!.state!.text, "0,1,2");
    expect(infos.get(Test3Action)!.state!.text, "0,1,2,2,3");

    // But get is useful if some action is repeated, then you can get by type and repeating order.
    expect(infos.get(Test1Action, 1)!.state!.text, "0,1");
    expect(infos.get(Test2Action, 1)!.state!.text, "0,1,2");
    expect(infos.get(Test2Action, 2)!.state!.text, "0,1,2,2");
    expect(infos.get(Test3Action, 1)!.state!.text, "0,1,2,2,3");

    // If the action is not repeated to that order, return null;
    expect(infos.get(Test3Action, 2), isNull);
    expect(infos.get(Test3Action, 500), isNull);

    // Get repeated actions as list.
    List<TestInfo<AppState?>?> action2s = infos.getAll(Test2Action);
    expect(action2s.length, 2);
    expect(action2s[0]!.state!.text, "0,1,2");
    expect(action2s[1]!.state!.text, "0,1,2,2");
  });

  test('Dispatch a few actions and wait for all of them, in ANY order. '
      'Ignore some actions. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    TestInfoList<AppState?> infos = await storeTester.waitAllUnordered(
      [Test1Action, Test3Action],
      timeoutInSeconds: 1,
      ignore: [Test2Action],
    );

    // The states are indexed by order of dispatching
    // (doesn't matter the order we were expecting them).
    expect(infos.length, 2);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2,2,3");
    expect(infos.getIndex(0).errors, isEmpty);
    expect(infos.getIndex(1).errors, isEmpty);
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Ignore some actions. '
      'Get the end state.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test5Action());
    storeTester.dispatch(Test4Action());

    TestInfo<AppState?> info = await (storeTester.waitAllGetLast(
      [Test1Action, Test3Action, Test5Action],
      ignore: [Test2Action, Test4Action],
    ));

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(info.state!.text, "0,4,1,2,2,3,4,2,4,5");
    expect(info.errors, isEmpty);
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Ignore some actions. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test5Action());
    storeTester.dispatch(Test4Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test1Action, Test3Action, Test5Action],
      ignore: [Test2Action, Test4Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,4,1,2,2,3,4,2,4,5");
    expect(infos.last.errors, isEmpty);

    // Only 3 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 3);
    expect(infos.getIndex(0).state!.text, "0,4,1");
    expect(infos.getIndex(1).state!.text, "0,4,1,2,2,3");
    expect(infos.getIndex(2).state!.text, "0,4,1,2,2,3,4,2,4,5");
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Ignore some actions, including one which we are also waiting for it. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());

    // We are waiting for this Test2Action (after Test1Action) which would otherwise be ignored.
    storeTester.dispatch(Test2Action());

    storeTester.dispatch(Test3Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test1Action, Test2Action, Test3Action],
      ignore: [Test2Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,1,2,3");
    expect(infos.last.errors, isEmpty);

    // Only 3 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 3);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(2).state!.text, "0,1,2,3");
  });

  test('Dispatch a few actions and wait for all of them, in order. '
      'Ignore some actions, including one which we are also waiting for it. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());

    // We are waiting for this Test4Action (after Test3Action) which is otherwise ignored.
    storeTester.dispatch(Test4Action());

    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test4Action());
    storeTester.dispatch(Test5Action());
    storeTester.dispatch(Test4Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test1Action, Test3Action, Test4Action, Test5Action],
      ignore: [Test2Action, Test4Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,4,1,2,2,3,4,2,4,5");
    expect(infos.last.errors, isEmpty);

    // Only 4 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0,4,1");
    expect(infos.getIndex(1).state!.text, "0,4,1,2,2,3");
    expect(infos.getIndex(2).state!.text, "0,4,1,2,2,3,4");
    expect(infos.getIndex(3).state!.text, "0,4,1,2,2,3,4,2,4,5");
  });

  test('Dispatch a few actions, some async that dispatch others, '
      'and wait for all of them, in order. '
      'Ignore some actions, including one which we are also waiting for it. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test6Action will dispatch actions 1, 2 and 3, and only then it will finish.
    storeTester.dispatch(Test6Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test6Action, Test1Action, Test2Action, Test3Action],
      ignore: [Test6Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,1,2,3,6");
    expect(infos.last.errors, isEmpty);

    // Only 4 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 4);
    expect(infos.getIndex(0).state!.text, "0,1");
    expect(infos.getIndex(1).state!.text, "0,1,2");
    expect(infos.getIndex(2).state!.text, "0,1,2,3");
    expect(infos.getIndex(3).state!.text, "0,1,2,3,6");
  });

  test('Dispatch a more complex action sequence. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test6Action will dispatch actions 1, 2 and 3, and only then it will finish.
    storeTester.dispatch(Test7Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [
        Test7Action,
        Test4Action,
        Test6Action,
        Test1Action,
        Test2Action,
        Test3Action,
        Test5Action,
      ],
      ignore: [Test2Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,4,1,2,3,6,2,5,7");
    expect(infos.last.errors, isEmpty);

    // Only 7 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 7);
    expect(infos.getIndex(0).state!.text, "0,4");
    expect(infos.getIndex(1).state!.text, "0,4,1");
    expect(infos.getIndex(2).state!.text, "0,4,1,2");
    expect(infos.getIndex(3).state!.text, "0,4,1,2,3");
    expect(infos.getIndex(4).state!.text, "0,4,1,2,3,6");
    expect(infos.getIndex(5).state!.text, "0,4,1,2,3,6,2,5");
    expect(infos.getIndex(6).state!.text, "0,4,1,2,3,6,2,5,7");
  });

  test('Dispatch a more complex action sequence. '
      'One of the actions contains "await". '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test6bAction will dispatch actions 1, 2 and 3, and only then it will finish.
    storeTester.dispatch(Test7bAction());

    TestInfoList<AppState?> infos = await storeTester.waitAll([
      Test7bAction,
      Test4Action,
      Test6bAction,
      Test1Action,
      Test2Action,
      Test5Action,
      Test2Action,
      Test3Action,
    ]);

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,4,1,2,5,7b,2,3,6b");
    expect(infos.last.errors, isEmpty);

    // All 8 states were collected.
    expect(infos.length, 8);
  });

  test('Dispatch a more complex actions sequence. '
      'One of the actions contains "await". '
      'Ignore an action. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test6bAction will dispatch actions 1, 2 and 3, and only then it will finish.
    storeTester.dispatch(Test7bAction());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [
        Test7bAction,
        Test4Action,
        Test6bAction,
        Test1Action,
        Test2Action,
        Test5Action,
        Test3Action,
      ],
      ignore: [Test2Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,4,1,2,5,7b,2,3,6b");
    expect(infos.last.errors, isEmpty);

    // Only 7 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 7);
  });

  test('Dispatch a more complex actions sequence. '
      'An ignored action will finish after all others have started. '
      'Get all of the intermediary states.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    // Test9Action will dispatch Test2Action after some delay.
    storeTester.dispatch(Test8Action());

    storeTester.dispatch(Test9Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test9Action, Test2Action],
      ignore: [Test8Action],
    );

    // All actions affect the state, even the ones ignored by the store-tester.
    // However, ignored action can run any number of times.
    expect(infos.last.state!.text, "0,2,8,9");
    expect(infos.last.errors, isEmpty);

    // Only 2 states were collected. The ignored action doesn't generate info.
    expect(infos.length, 2);
    expect(infos.getIndex(0).state!.text, "0,2");
    expect(infos.getIndex(1).state!.text, "0,2,8,9");
  });

  test('An ignored action starts after the last expected actions starts, '
      'but before this last expected action finishes.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test9Action());
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test9Action());
    storeTester.dispatch(Test1Action());

    TestInfoList<AppState?> infos = await storeTester.waitAll(
      [Test9Action, Test9Action],
      ignore: [Test1Action],
    );

    expect(infos.last.state!.text, "0,1,1,9,9");
    expect(infos.last.errors, isEmpty);
    expect(infos.length, 2);
    expect(infos.getIndex(0).state!.text, "0,1,1,9");
    expect(infos.getIndex(1).state!.text, "0,1,1,9,9");
  });

  // TODO: THIS ONE IS FAILING. FIX!!!
  test(
    "Wait for a sync action that dispatches an async action which is ignored.",
    () async {
      var storeTester = createStoreTester();

      storeTester.dispatch(Test12Action());
      storeTester.dispatch(Test12Action());

      var infos = await storeTester.waitAll(
        [Test12Action, Test12Action],
        ignore: [Test13Action],
      );

      expect(infos.getIndex(0).state.text, "0,12");
      expect(infos.getIndex(1).state.text, "0,12,12");
    },
  );

  test('Makes sure we wait until the END of all ignored actions.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test6Action());

    expect(
      () async => await storeTester.waitAllGetLast(
        [Test1Action, Test2Action],
        ignore: [Test6Action],
      ),
      throwsA(anything),
    );
  });

  test('Makes sure we wait until the END of all ignored actions.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test6Action());
    TestInfo<AppState?> info = await (storeTester.waitAllGetLast(
      [Test1Action, Test2Action, Test3Action],
      ignore: [Test6Action],
    ));
    expect(info.state!.text, "0,1,2,3");
    expect(info.errors, isEmpty);

    storeTester.dispatch(Test6Action());
    info = await (storeTester.waitAllGetLast([
      Test6Action,
      Test1Action,
      Test2Action,
      Test3Action,
    ]));

    expect(info.state!.text, "0,1,2,3,6,1,2,3,6");
  });

  test('Makes sure we wait until the END of all ignored actions.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test6Action());
    TestInfo<AppState?> info = await (storeTester.waitAllUnorderedGetLast(
      [Test1Action, Test2Action, Test3Action],
      ignore: [Test6Action],
    ));
    expect(info.state!.text, "0,1,2,3");
    expect(info.errors, isEmpty);

    storeTester.dispatch(Test6Action());
    info = await (storeTester.waitAllGetLast([
      Test6Action,
      Test1Action,
      Test2Action,
      Test3Action,
    ]));
    expect(info.state!.text, "0,1,2,3,6,1,2,3,6");
  });

  test('Makes sure we wait until the END of all ignored actions.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test6Action());
    TestInfo<AppState?> info = await (storeTester.waitAllUnorderedGetLast(
      [Test1Action, Test2Action],
      ignore: [Test3Action, Test6Action],
    ));
    expect(info.state!.text, "0,1,2");
    expect(info.errors, isEmpty);

    // Now waits Test4Action just to make sure Test3Action hasn't leaked.
    storeTester.dispatch(Test4Action());
    info = await (storeTester.waitAllGetLast([Test4Action]));
    expect(info.state!.text, "0,1,2,3,6,4");
    expect(info.errors, isEmpty);
  });

  test('Makes sure we wait until the END of all ignored actions.', () async {
    //
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test6cAction());

    expect(
      () async => await storeTester.waitAllUnorderedGetLast(
        [Test1Action, Test2Action],
        ignore: [Test3bAction, Test6cAction],
      ),
      throwsA(StoreException("Got this unexpected action: Test4Action INI.")),
    );
  });

  test('Error message when time is out.', () async {
    //
    var storeTester = createStoreTester();
    await storeTester.waitAllUnordered([Test1Action], timeoutInSeconds: 1).then(
      (_) {
        fail('There was no timeout.');
        return null; // ignore: dead_code
      },
      onError: expectAsync1((dynamic error) {
        expect(error, StoreExceptionTimeout());
      }),
    );
  });

  //

  test('An action dispatches other actions, and one of them throws an error. '
      'Wait until that action finishes, '
      'and check the error.', () async {
    var storeTester = createStoreTester();

    runZonedGuarded(
      () {
        storeTester.dispatch(Test10aAction());
      },
      (error, stackTrace) {
        expect(error, const UserException("Hello!"));
      },
    );

    TestInfo<AppState?> info = await storeTester.waitUntil(Test11aAction);
    expect(info.error, const UserException("Hello!"));
    expect(info.processedError, null);
    expect(info.state!.text, "0,1,2");
    expect(info.ini, false);
  });

  test('An action dispatches other actions, and one of them throws an error. '
      'Wait until that action finishes, '
      'and check the error.', () async {
    var storeTester = createStoreTester();

    runZonedGuarded(
      () {
        storeTester.dispatch(Test10bAction());
      },
      (error, stackTrace) {
        expect(error, const UserException("Hello!"));
      },
    );

    TestInfo<AppState?> info = await storeTester.waitUntil(Test11bAction);
    expect(info.error, const UserException("Hello!"));
    expect(info.processedError, null);
    expect(info.state!.text, "0,1,2");
    expect(info.ini, false);
  });

  test('An action dispatches other actions, and one of them throws an error. '
      'Wait until that action finishes, '
      'and check the error.', () async {
    var storeTester = createStoreTester();

    runZonedGuarded(
      () {
        storeTester.dispatch(Test10cAction());
      },
      (error, stackTrace) {
        expect(error, const UserException("Hello!"));
      },
    );

    TestInfo<AppState?> info = await storeTester.waitUntil(Test11bAction);
    expect(info.error, const UserException("Hello!"));
    expect(info.processedError, null);
    expect(info.state!.text, "0,1,2,3");
    expect(info.ini, false);
  });

  test('An action dispatches other actions, and one of them '
      '(a sync one) throws an error. '
      'Wait until the error TYPE is thrown, '
      'and check the error.', () async {
    var storeTester = createStoreTester();

    runZonedGuarded(() {
      storeTester.dispatch(Test10aAction());
    }, (error, stackTrace) {});

    TestInfo<AppState?> info = await (storeTester.waitUntilErrorGetLast(
      error: UserException,
      timeoutInSeconds: 1,
    ));

    expect(info.error, const UserException("Hello!"));
    expect(info.processedError, null);
    expect(info.state!.text, "0,1,2");
    expect(info.ini, false);
  });

  test('An action dispatches other actions, and one of them '
      '(an async one) throws an error. '
      'Wait until the error (compare using equals) is thrown, '
      'and check the error.', () async {
    var storeTester = createStoreTester();

    runZonedGuarded(() {
      storeTester.dispatch(Test10aAction());
    }, (error, stackTrace) {});

    TestInfo<AppState?> info = await (storeTester.waitUntilErrorGetLast(
      error: const UserException("Hello!"),
      timeoutInSeconds: 1,
    ));

    expect(info.error, const UserException("Hello!"));
    expect(info.processedError, null);
    expect(info.state!.text, "0,1,2");
    expect(info.ini, false);
  });

  test('The lastInfo can be accessed through StoreTester.lastInfo.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    var condition = (TestInfo<AppState?>? info) => info!.state!.text == "0,1,2";
    await storeTester.waitConditionGetLast(condition);

    // Same as expect(info1.state.text, "0,1,2");
    expect(storeTester.lastInfo.state.text, "0,1,2");

    // Same as expect(info1.ini, false);
    expect(storeTester.lastInfo.ini, false);

    await storeTester.waitConditionGetLast(
      (info) => info.state.text == "0,1,2,3,4",
    );

    // Same as expect(info2.state.text, "0,1,2,3,4");
    expect(storeTester.lastInfo.state.text, "0,1,2,3,4");

    // Same as expect(info1.ini, false);
    expect(storeTester.lastInfo.ini, false);
  });

  test('Wait condition with testImmediately true/false.', () async {
    // ---

    // 1) If testImmediately=false, it should timeout, because it will wait until an Action
    // is dispatched, and after that it's not "0" anymore.
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    await storeTester
        .waitConditionGetLast(
          (info) => info.state.text == "0",
          testImmediately: false,
          timeoutInSeconds: 1,
        )
        .then(
          (_) {
            throw AssertionError();
            return null; // ignore: dead_code
          },
          onError: expectAsync1((Object error) {
            expect(error, const TypeMatcher<StoreException>());
            expect(error.toString(), "Timeout.");
          }),
        );

    expect(storeTester.state.text, "0,1,2,3,4");

    // ---

    // 2) If testImmediately=true, it should work, because it will test before any Action
    // is dispatched, and that's already "0".
    storeTester = createStoreTester();
    expect(storeTester.state.text, "0");
    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());
    storeTester.dispatch(Test3Action());
    storeTester.dispatch(Test4Action());

    TestInfo<AppState?> info = await (storeTester.waitConditionGetLast(
      (info) => info.state.text == "0",
      timeoutInSeconds: 1,
    ));

    expect(info.state!.text, "0");
    expect(storeTester.state.text, "0,1,2,3,4");

    // ---

    // 3) Let's see if the current testInfo is kept.
    info = await (storeTester.waitConditionGetLast(
      (info) => info.state.text == "0,1,2,3,4",
      timeoutInSeconds: 1,
    ));

    expect(info.state!.text, "0,1,2,3,4");
    expect(storeTester.state.text, "0,1,2,3,4");

    // ---

    // 4) Let's see if the current testInfo is kept.
    storeTester.dispatch(Test5Action());

    info = await (storeTester.waitConditionGetLast(
      (info) => info.state.text == "0,1,2,3,4",
      timeoutInSeconds: 1,
    ));

    expect(info.state!.text, "0,1,2,3,4");
    expect(storeTester.state.text, "0,1,2,3,4,5");
  });

  test("Wait condition with testImmediately true "
      "should not see the action of previous test-infos.", () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());

    TestInfoList<AppState?> infos = await storeTester.waitCondition(
      (info) => info.state.text == "0,1",
      testImmediately: true,
    );

    expect(infos[Test1Action]!.action, isA<Test1Action>());
    expect(storeTester.currentTestInfo.action, isA<Test1Action>());

    infos = await storeTester.waitCondition((info) {
      if (info.action is Test1Action) throw AssertionError();
      return true;
    }, testImmediately: true);
  });

  test(
    "Wait condition with testImmediately true "
    "should not see the action of previous test-infos (a more realistic test).",
    () async {
      var storeTester = createStoreTester();
      expect(storeTester.state.text, "0");

      storeTester.dispatch(Test1Action());

      TestInfoList<AppState?> infos = await storeTester.waitCondition(
        (info) => info.state.text == "0,1",
        testImmediately: true,
      );

      expect(infos, hasLength(1));
      expect(infos[Test1Action]!.state!.text, "0,1");
      expect(storeTester.currentTestInfo.action, isA<Test1Action>());
      expect(storeTester.currentTestInfo.state.text, "0,1");

      storeTester.dispatch(Test2Action());
      storeTester.dispatch(Test1Action());

      bool hasDispatchedAction1 = false;

      infos = await storeTester.waitCondition((info) {
        if (info.action is Test1Action) hasDispatchedAction1 = true;
        return hasDispatchedAction1 && info.state.text.contains(",2");
      }, testImmediately: true);

      expect(infos, hasLength(2));
      expect(infos[Test2Action]!.state!.text, "0,1,2");
      expect(infos[Test1Action]!.state!.text, "0,1,2,1");
    },
  );

  test(
    'Two simultaneous store testers will receive the same state changes.',
    () async {
      var storeTester1 = createStoreTester();
      var storeTester2 = StoreTester.from(storeTester1.store);

      expect(storeTester1.state.text, "0");
      expect(storeTester2.state.text, "0");

      storeTester1.dispatch(Test1Action());
      storeTester1.dispatch(Test2Action());
      storeTester1.dispatch(Test3Action());
      storeTester1.dispatch(Test4Action());

      TestInfo<AppState?> info1 = await (storeTester1.waitConditionGetLast(
        (info) => info.state.text == "0,1,2,3",
        timeoutInSeconds: 1,
      ));

      TestInfo<AppState?> info2 = await (storeTester2.waitConditionGetLast(
        (info) => info.state.text == "0,1",
        timeoutInSeconds: 1,
      ));

      expect(info1.state!.text, "0,1,2,3");
      expect(info2.state!.text, "0,1");
      expect(storeTester1.state.text, "0,1,2,3,4");
      expect(storeTester2.state.text, "0,1,2,3,4");
    },
  );

  test('StoreTester.dispatchState.', () async {
    var storeTester = createStoreTester();
    expect(storeTester.state.text, "0");

    storeTester.dispatch(Test1Action());
    storeTester.dispatch(Test2Action());

    // Remove state "1" from the stream, but not state "2".
    await storeTester.waitUntil(Test1Action);
    expect(storeTester.lastInfo.state.text, "0,1");
    expect(storeTester.state.text, "0,1,2");

    // When we dispatchState, it empties the stream.
    // This means state "2" will be removed.
    await storeTester.dispatchState(AppState("my state"));
    expect(storeTester.lastInfo.state.text, "my state");
    expect(storeTester.state.text, "my state");
    storeTester.dispatch(Test3Action());
    expect(storeTester.state.text, "my state,3");
    expect(storeTester.lastInfo.state.text, "my state");

    await storeTester.waitUntil(Test3Action);
    expect(storeTester.lastInfo.state.text, "my state,3");
    expect(storeTester.state.text, "my state,3");
  });
}
