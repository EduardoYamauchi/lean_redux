import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

class IncAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class DoubleAction extends ReduxAction<int> {
  @override
  int reduce() => state * 2;
}

class AddTenAction extends ReduxAction<int> {
  @override
  int reduce() => state + 10;
}

class AsyncIncAction extends ReduxAction<int> {
  AsyncIncAction([this.millis = 1]);

  final int millis;

  @override
  Future<int> reduce() async {
    await Future<void>.delayed(Duration(milliseconds: millis));
    return state + 1;
  }
}

class AsyncAddTenAction extends ReduxAction<int> {
  AsyncAddTenAction([this.millis = 1]);

  final int millis;

  @override
  Future<int> reduce() async {
    await Future<void>.delayed(Duration(milliseconds: millis));
    return state + 10;
  }
}

class ThrowUserExceptionAction extends ReduxAction<int> {
  @override
  int reduce() => throw const UserException('Invalid value');
}

class WrappedError implements Exception {
  const WrappedError(this.msg);

  final String msg;

  @override
  bool operator ==(Object other) => other is WrappedError && other.msg == msg;

  @override
  int get hashCode => msg.hashCode;
}

class ThrowAndWrapAction extends ReduxAction<int> {
  @override
  int reduce() => throw StateError('broken');

  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      const WrappedError('wrapped');
}

class ThrowAndWrapInUserExceptionAction extends ReduxAction<int> {
  @override
  int reduce() => throw StateError('broken');

  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      const UserException('wrapped');
}

class IncOnInitConnector extends StatelessWidget {
  const IncOnInitConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
    converter: (store) => store.state,
    onInit: (store) => store.dispatch(IncAction()),
    builder: (context, value) => const SizedBox(),
  );
}

void main() {
  late bool previousPrintDefaultDebugInfo;

  setUp(() {
    previousPrintDefaultDebugInfo = StoreTester.printDefaultDebugInfo;
    StoreTester.printDefaultDebugInfo = false;
  });

  tearDown(() {
    StoreTester.printDefaultDebugInfo = previousPrintDefaultDebugInfo;
  });

  group('StoreTester construction', () {
    test(
      'A custom testInfoPrinter receives the INI and END info of actions.',
      () async {
        final printed = <TestInfo>[];
        final tester = StoreTester<int>(
          initialState: 0,
          testInfoPrinter: printed.add,
        );

        expect(tester.store.testInfoPrinter, isNotNull);

        await tester.dispatchAndWait(IncAction());

        expect(printed.map((info) => info.ini), [true, false]);
        expect(printed.map((info) => info.action.runtimeType), [
          IncAction,
          IncAction,
        ]);
        expect(printed.last.state, 1);
      },
    );

    test('With shouldThrowUserExceptions true, a UserException is thrown '
        'by the dispatch instead of being swallowed.', () async {
      final tester = StoreTester<int>(
        initialState: 0,
        shouldThrowUserExceptions: true,
      );

      expect(
        () => tester.dispatchSync(ThrowUserExceptionAction()),
        throwsA(const UserException('Invalid value')),
      );

      // The TestErrorObserver asks the store to throw every error.
      expect(
        TestErrorObserver<int>().observe(
          const UserException('x'),
          StackTrace.current,
          IncAction(),
          tester.store,
        ),
        isTrue,
      );
    });

    test('With shouldThrowUserExceptions false, a UserException is swallowed '
        'and goes to the errors queue.', () async {
      final tester = StoreTester<int>(initialState: 0);

      final status = await tester.dispatchAndWait(ThrowUserExceptionAction());

      expect(status.isCompletedFailed, isTrue);
      expect(tester.store.errors, [const UserException('Invalid value')]);
    });

    test('StoreTester.simple does not install a printer, '
        'but still records the dispatched actions.', () async {
      final store = Store<int>(initialState: 5);
      final tester = StoreTester<int>.simple(store);

      expect(store.testInfoPrinter, isNull);
      expect(tester.store, same(store));

      tester.dispatch(IncAction());
      final info = await tester.waitUntil(IncAction);

      expect(info.isEND, isTrue);
      expect(info.state, 6);
      expect(tester.state, 6);
      expect(tester.lastInfo, same(info));
    });
  });

  group('StoreTester mocks', () {
    test(
      'addMock replaces the dispatched action and returns the MockStore.',
      () {
        final tester = StoreTester<int>(initialState: 3);

        final result = tester.addMock(IncAction, DoubleAction());

        expect(result, same(tester.store));
        expect(tester.mocks!.keys, [IncAction]);

        tester.dispatchSync(IncAction());
        expect(tester.state, 6);
      },
    );

    test(
      'addMocks adds all given mocks, and the mocks setter replaces them.',
      () {
        final tester = StoreTester<int>(initialState: 1);

        final result = tester.addMocks({
          IncAction: DoubleAction(),
          DoubleAction: AddTenAction(),
        });
        expect(result, same(tester.store));
        expect(tester.mocks!.keys.toSet(), {IncAction, DoubleAction});

        tester.dispatchSync(IncAction()); // Mocked by DoubleAction: 1 * 2.
        tester.dispatchSync(DoubleAction()); // Mocked by AddTenAction: 2 + 10.
        expect(tester.state, 12);

        tester.mocks = {IncAction: AddTenAction()};
        expect(tester.mocks!.keys, [IncAction]);

        tester.dispatchSync(DoubleAction()); // Not mocked anymore: 12 * 2.
        tester.dispatchSync(IncAction()); // Mocked by AddTenAction: 24 + 10.
        expect(tester.state, 34);
      },
    );

    test('clearMocks removes all mocks, so the original actions run.', () {
      final tester = StoreTester<int>(
        initialState: 1,
        mocks: {IncAction: DoubleAction()},
      );

      final result = tester.clearMocks();

      expect(result, same(tester.store));
      expect(tester.mocks, isNull);

      tester.dispatchSync(IncAction());
      expect(tester.state, 2);
    });
  });

  group('StoreTester dispatch helpers', () {
    test('dispatchSync and dispatchAndWait return the final status.', () async {
      final tester = StoreTester<int>(initialState: 0);

      final syncStatus = tester.dispatchSync(IncAction());
      expect(syncStatus.isCompletedOk, isTrue);
      expect(tester.state, 1);

      final asyncStatus = await tester.dispatchAndWait(AsyncIncAction());
      expect(asyncStatus.isCompletedOk, isTrue);
      expect(tester.state, 2);
    });

    test('dispatchAndWaitGetInfo returns the END info of that exact action, '
        'ignoring other actions.', () async {
      final tester = StoreTester<int>(initialState: 0);

      tester.dispatch(AddTenAction());
      final action = AsyncIncAction();
      final info = await tester.dispatchAndWaitGetInfo(action);

      expect(info.action, same(action));
      expect(info.isEND, isTrue);
      expect(info.state, 11);
      expect(tester.lastInfo, same(info));
    });

    test('defineState changes the state without dispatching any action.', () {
      final tester = StoreTester<int>(initialState: 0);
      final dispatchCount = tester.store.dispatchCount;

      tester.defineState(42);

      expect(tester.state, 42);
      expect(tester.store.dispatchCount, dispatchCount);
    });

    test('ignore returns a mutable copy of the global ignore list.', () {
      final tester = StoreTester<int>(initialState: 0, ignore: [IncAction]);

      final ignore = tester.ignore;
      expect(ignore, [IncAction]);

      ignore.add(DoubleAction);
      expect(tester.ignore, [IncAction]);
    });

    test('ignore is empty when no global ignore list is given.', () {
      final tester = StoreTester<int>(initialState: 0);
      expect(tester.ignore, isEmpty);
    });
  });

  group('StoreTester wait methods', () {
    test(
      'waitUntilError returns all END infos until the error matches.',
      () async {
        final tester = StoreTester<int>(initialState: 0);

        tester.dispatch(IncAction());
        expect(
          () => tester.dispatch(ThrowAndWrapAction()),
          throwsA(const WrappedError('wrapped')),
        );

        final infos = await tester.waitUntilError(error: StateError);

        expect(infos.length, 2);
        expect(infos.first.action, isA<IncAction>());
        expect(infos.first.error, isNull);
        expect(infos.last.action, isA<ThrowAndWrapAction>());
        expect(infos.last.error, isA<StateError>());
        expect(tester.lastInfo, same(infos.last));
      },
    );

    test(
      'waitUntilErrorGetLast matches the processed error by type or by value.',
      () async {
        final tester = StoreTester<int>(initialState: 0);

        tester.dispatch(IncAction());
        expect(
          () => tester.dispatch(ThrowAndWrapAction()),
          throwsA(const WrappedError('wrapped')),
        );
        var info = await tester.waitUntilErrorGetLast(
          error: StateError,
          processedError: WrappedError,
        );
        expect(info.action, isA<ThrowAndWrapAction>());
        expect(info.error, isA<StateError>());
        expect(info.processedError, const WrappedError('wrapped'));
        expect(tester.lastInfo, same(info));

        expect(
          () => tester.dispatch(ThrowAndWrapAction()),
          throwsA(const WrappedError('wrapped')),
        );
        info = await tester.waitUntilErrorGetLast(
          processedError: const WrappedError('wrapped'),
        );
        expect(info.action, isA<ThrowAndWrapAction>());
        expect(info.processedError, const WrappedError('wrapped'));
      },
    );

    test(
      'waitUntilError skips infos whose processed error does not match.',
      () async {
        final tester = StoreTester<int>(initialState: 0);

        expect(
          () => tester.dispatch(ThrowAndWrapAction()),
          throwsA(const WrappedError('wrapped')),
        );
        expect(
          () => tester.dispatch(ThrowAndWrapAction()),
          throwsA(const WrappedError('wrapped')),
        );

        final infos = await tester
            .waitUntilError(
              error: StateError,
              processedError: StateError,
              timeoutInSeconds: 0,
            )
            .then<Object>((value) => value, onError: (Object e) => e);

        // No info has a processed error of type StateError.
        expect(infos, isA<StoreExceptionTimeout>());
      },
    );

    test('A UserException returned by wrapError is not a processed error: '
        'it goes to the error queue.', () async {
      final tester = StoreTester<int>(initialState: 0);

      tester.dispatch(ThrowAndWrapInUserExceptionAction());

      final info = await tester.waitUntilErrorGetLast(
        error: StateError,
        timeoutInSeconds: 1,
      );
      expect(info.processedError, isNull);
      expect(info.errors.single, const UserException('wrapped'));
    });

    test('waitUntilAny returns the END info of the first action of any '
        'of the given types, ignoring other types.', () async {
      final tester = StoreTester<int>(initialState: 1);

      tester.dispatch(IncAction()); // 2
      tester.dispatch(DoubleAction()); // 4
      tester.dispatch(AddTenAction()); // 14

      final info = await tester.waitUntilAny([AddTenAction, DoubleAction]);

      expect(info.action, isA<DoubleAction>());
      expect(info.isEND, isTrue);
      expect(info.state, 4);
      expect(tester.lastInfo, same(info));

      final next = await tester.waitUntilAny([AddTenAction]);
      expect(next.state, 14);
    });

    test('waitAll throws when it sees the END of an action '
        'it did not see starting.', () async {
      final tester = StoreTester<int>(initialState: 0);

      tester.dispatch(AsyncIncAction(5));
      // Consumes only the INI of AsyncIncAction.
      await tester.waitCondition(
        (info) => info.action is AsyncIncAction && info.isINI,
        testImmediately: false,
        ignoreIni: false,
      );

      tester.dispatch(AsyncAddTenAction(20));

      await expectLater(
        tester.waitAll([AsyncAddTenAction]),
        throwsA(
          isA<StoreException>().having(
            (e) => e.toString(),
            'message',
            contains('Got this unexpected action: AsyncIncAction END.'),
          ),
        ),
      );

      // Lets the pending action finish before the test ends.
      await tester.store.waitActions(completeImmediately: true);
    });

    test('waitAllUnordered throws when an action type is both '
        'expected and ignored.', () async {
      final tester = StoreTester<int>(initialState: 0);

      await expectLater(
        tester.waitAllUnordered(
          [IncAction, DoubleAction],
          ignore: [DoubleAction],
        ),
        throwsA(
          isA<StoreException>().having(
            (e) => e.toString(),
            'message',
            contains('should not be expected and ignored'),
          ),
        ),
      );
    });

    test('waitAllUnordered throws when it sees the END of an action '
        'it did not see starting.', () async {
      final tester = StoreTester<int>(initialState: 0);

      tester.dispatch(AsyncIncAction(5));
      await tester.waitCondition(
        (info) => info.action is AsyncIncAction && info.isINI,
        testImmediately: false,
        ignoreIni: false,
      );

      tester.dispatch(AsyncAddTenAction(20));

      await expectLater(
        tester.waitAllUnordered([AsyncAddTenAction]),
        throwsA(
          isA<StoreException>().having(
            (e) => e.toString(),
            'message',
            contains('Unexpected action was dispatched: AsyncIncAction END.'),
          ),
        ),
      );

      // Lets the pending action finish before the test ends.
      await tester.store.waitActions(completeImmediately: true);
    });

    test('waitAllUnordered waits for the ignored actions to finish, '
        'and accepts ignored actions that started before the wait.', () async {
      final tester = StoreTester<int>(initialState: 0);

      // An ignored action that starts before the wait begins.
      tester.dispatch(AsyncIncAction(5));
      await tester.waitCondition(
        (info) => info.action is AsyncIncAction && info.isINI,
        testImmediately: false,
        ignoreIni: false,
      );

      // An ignored action that starts during the wait, and ends last.
      tester.dispatch(AsyncAddTenAction(30));
      tester.dispatch(DoubleAction());

      final infos = await tester.waitAllUnordered(
        [DoubleAction],
        ignore: [AsyncIncAction, AsyncAddTenAction],
      );

      expect(infos.length, 1);
      expect(infos.first.action, isA<DoubleAction>());
      // Both ignored actions finished before the wait returned.
      expect(tester.state, 11);
      expect(tester.lastInfo, same(infos.last));
    });

    test('After a timeout, the tester keeps working '
        'for actions dispatched afterwards.', () async {
      final tester = StoreTester<int>(initialState: 0);

      await expectLater(
        tester.waitUntil(IncAction, timeoutInSeconds: 0),
        throwsA(isA<StoreExceptionTimeout>()),
      );

      final future = tester.waitUntil(IncAction, timeoutInSeconds: 5);
      tester.dispatch(IncAction());
      final info = await future;

      expect(info.action, isA<IncAction>());
      expect(info.state, 1);
    });

    test('cancel stops recording the dispatched actions.', () async {
      final tester = StoreTester<int>(initialState: 0);

      await tester.cancel();

      tester.dispatch(IncAction());
      await Future<void>.delayed(const Duration(milliseconds: 5));

      expect(tester.state, 1);
      await expectLater(
        tester.waitUntil(IncAction, timeoutInSeconds: 0),
        throwsA(isA<StoreExceptionTimeout>()),
      );
    });
  });

  group('StoreExceptionTimeout', () {
    test('toString lists the details added by waitAllUnordered.', () async {
      final tester = StoreTester<int>(initialState: 0);

      Object? error;
      try {
        await tester.waitAllUnordered([IncAction], timeoutInSeconds: 0);
      } catch (e) {
        error = e;
      }

      expect(error, isA<StoreExceptionTimeout>());
      final timeout = error as StoreExceptionTimeout;
      expect(timeout.details, [
        'These actions were not dispatched: [IncAction] INI.',
        "These actions haven't finished: [IncAction] END.",
      ]);
      expect(
        timeout.toString(),
        'Timeout.\nDetails:\n'
        '- These actions were not dispatched: [IncAction] INI.\n'
        "- These actions haven't finished: [IncAction] END.",
      );
    });

    test('Timeouts are equal to each other, and have the same hashCode.', () {
      final timeout1 = StoreExceptionTimeout();
      final timeout2 = StoreExceptionTimeout()..addDetail('detail');

      expect(timeout1, timeout2);
      expect(timeout1.hashCode, timeout2.hashCode);
      expect(timeout1.toString(), 'Timeout.');
      expect(timeout1 == StoreException('Timeout.'), isFalse);
    });
  });

  group('StoreTester.getConnectorTester', () {
    test(
      'Runs the onInit of a StoreConnector against the tester store.',
      () async {
        final tester = StoreTester<int>(initialState: 0);

        final connectorTester = tester.getConnectorTester<int>(
          const IncOnInitConnector(),
        );

        expect(connectorTester.store, same(tester.store));

        connectorTester.runOnInit();
        final info = await tester.waitUntil(IncAction);

        expect(info.state, 1);
      },
    );
  });

  group('TestInfoList', () {
    test(
      'The collection methods operate on the END infos, in order.',
      () async {
        final tester = StoreTester<int>(initialState: 1);

        tester.dispatch(IncAction()); // 2
        tester.dispatch(DoubleAction()); // 4
        tester.dispatch(IncAction()); // 5

        final infos = await tester.waitAll([
          IncAction,
          DoubleAction,
          IncAction,
        ]);

        final visited = <int>[];
        infos.forEach((info) => visited.add(info.state));
        expect(visited, [2, 4, 5]);

        expect(infos.firstWhere((info) => info.action is IncAction).state, 2);
        expect(
          infos.firstWhere(
            (info) => info.state > 100,
            orElse: () => infos.last,
          ),
          same(infos.last),
        );

        expect(infos.lastWhere((info) => info.action is IncAction).state, 5);
        expect(
          infos.lastWhere(
            (info) => info.state > 100,
            orElse: () => infos.first,
          ),
          same(infos.first),
        );

        expect(
          infos.singleWhere((info) => info.action is DoubleAction).state,
          4,
        );
        expect(
          () => infos.singleWhere((info) => info.action is IncAction),
          throwsStateError,
        );
        expect(
          infos.singleWhere(
            (info) => info.state > 100,
            orElse: () => infos.first,
          ),
          same(infos.first),
        );

        expect(
          infos.where((info) => info.action is IncAction).map((i) => i.state),
          [2, 5],
        );
        expect(infos.map((info) => info.state).toList(), [2, 4, 5]);

        final list = infos.toList();
        expect(list.map((info) => info.state), [2, 4, 5]);
        list.clear();
        expect(infos.length, 3);

        expect(
          () => infos.toList(growable: false).add(infos.first),
          throwsUnsupportedError,
        );

        final set = infos.toSet();
        expect(set.length, 3);
        expect(set.contains(infos.getIndex(1)), isTrue);
      },
    );
  });
}
