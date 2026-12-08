import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Check internet actions');

  Store<int> storeWith({required bool online, List<bool>? calls}) {
    final store = Store<int>(initialState: 0);
    store.internetChecker = () async {
      calls?.add(online);
      return online;
    };
    return store;
  }

  Bdd(feature)
      .scenario('CheckInternet runs the action when online.')
      .given('A store whose internet checker says online')
      .when('An action with CheckInternet is dispatched')
      .then('The action runs normally')
      .run((_) async {
        final store = storeWith(online: true);
        final status = await store.dispatchAndWait(CheckInternetAction());
        expect(status.isCompletedOk, isTrue);
        expect(store.state, 1);
        expect(store.errors, isEmpty);
      });

  Bdd(feature)
      .scenario('CheckInternet fails with a dialog when offline.')
      .given('A store whose internet checker says offline')
      .when('An action with CheckInternet is dispatched')
      .then('The action fails with a ConnectionException')
      .and('The error is queued to open a dialog')
      .run((_) async {
        final store = storeWith(online: false);
        final action = CheckInternetAction();
        final status = await store.dispatchAndWait(action);
        expect(status.isCompletedFailed, isTrue);
        expect(status.originalError, isA<ConnectionException>());
        expect(store.state, 0);
        expect(store.errors, hasLength(1));
        expect(store.errors.first.ifOpenDialog, isTrue);
        expect(store.errors.first.titleAndContent(), (
          'There is no Internet',
          'Please, verify your connection.',
        ));
      });

  Bdd(feature)
      .scenario('NoDialog fails without a dialog when offline.')
      .given('A store whose internet checker says offline')
      .when('An action with CheckInternet and NoDialog is dispatched')
      .then('The action fails, but no error is queued for a dialog')
      .run((_) async {
        final store = storeWith(online: false);
        final status = await store.dispatchAndWait(NoDialogAction());
        expect(status.isCompletedFailed, isTrue);
        expect((status.originalError as UserException).ifOpenDialog, isFalse);
        expect(store.errors, isEmpty);
        expect(
          store.exceptionFor(NoDialogAction)?.errorText,
          'No Internet connection',
        );
      });

  Bdd(feature)
      .scenario('AbortWhenNoInternet aborts silently when offline.')
      .given('A store whose internet checker says offline')
      .when('An action with AbortWhenNoInternet is dispatched')
      .then('The action is aborted, with no error and no state change')
      .run((_) async {
        final store = storeWith(online: false);
        final status = await store.dispatchAndWait(AbortAction());
        expect(status.isDispatchAborted, isTrue);
        expect(store.state, 0);
        expect(store.errors, isEmpty);
      });

  Bdd(feature)
      .scenario('AbortWhenNoInternet runs the action when online.')
      .given('A store whose internet checker says online')
      .when('An action with AbortWhenNoInternet is dispatched')
      .then('The action runs normally')
      .run((_) async {
        final store = storeWith(online: true);
        await store.dispatchAndWait(AbortAction());
        expect(store.state, 1);
      });

  Bdd(feature)
      .scenario('The simulation overrides the internet checker.')
      .given('A store whose internet checker says online')
      .when('forceInternetOnOffSimulation returns false')
      .then('The actions behave as offline, and the checker is not called')
      .run((_) async {
        final calls = <bool>[];
        final store = storeWith(online: true, calls: calls);
        store.forceInternetOnOffSimulation = () => false;

        await store.dispatchAndWait(AbortAction());
        expect(store.state, 0);
        expect(calls, isEmpty);

        store.forceInternetOnOffSimulation = () => null;
        await store.dispatchAndWait(AbortAction());
        expect(store.state, 1);
        expect(calls, [true]);
      });

  Bdd(feature)
      .scenario('The internet checker can be passed to the constructor.')
      .given('A store created with an internet checker that says offline')
      .when('An action with AbortWhenNoInternet is dispatched')
      .then('The action is aborted')
      .run((_) async {
        final store = Store<int>(
          initialState: 0,
          internetChecker: () async => false,
        );
        await store.dispatchAndWait(AbortAction());
        expect(store.state, 0);
      });

  Bdd(feature)
      .scenario('UnlimitedRetryCheckInternet retries until online.')
      .given('A store that is offline for the first two checks')
      .when('An action with UnlimitedRetryCheckInternet is dispatched')
      .then('It retries, and runs once the internet is back')
      .run((_) async {
        var checks = 0;
        final store = Store<int>(initialState: 0);
        store.internetChecker = () async => ++checks > 2;

        final action = RetryAction();
        await store.dispatchAndWait(action);
        expect(store.state, 1);
        expect(checks, 3);
        expect(action.attempts, 2);
        expect(action.messages.last, 'Retrying RetryAction (attempt 2).');
      });

  Bdd(feature)
      .scenario('The default internet checker returns a value.')
      .given('A store with the default internet checker')
      .when('The checker is called')
      .then('It completes with a bool, without throwing')
      .run((_) async {
        final store = Store<int>(initialState: 0);
        expect(store.internetChecker, same(defaultInternetChecker));
        expect(await store.internetChecker(), isA<bool>());
      });

  test('ConnectionException messages.', () {
    expect(ConnectionException.noConnectivity.titleAndContent(), (
      'There is no Internet',
      'Please, verify your connection.',
    ));
    expect(const ConnectionException(host: 'example.com').titleAndContent(), (
      'It was not possible to connect to example.com.',
      'Please, verify your connection.',
    ));
  });

  test('ConnectionException.noDialog turns the dialog off.', () {
    expect(ConnectionException.noConnectivity.ifOpenDialog, isTrue);
    expect(ConnectionException.noConnectivity.noDialog.ifOpenDialog, isFalse);
    expect(
      ConnectionException.noConnectivity.withDialog(false).ifOpenDialog,
      isFalse,
    );
  });
}

class CheckInternetAction extends ReduxAction<int> with CheckInternet {
  @override
  int reduce() => state + 1;
}

class NoDialogAction extends ReduxAction<int> with CheckInternet, NoDialog {
  @override
  int reduce() => state + 1;
}

class AbortAction extends ReduxAction<int> with AbortWhenNoInternet {
  @override
  int reduce() => state + 1;
}

class RetryAction extends ReduxAction<int> with UnlimitedRetryCheckInternet {
  final messages = <String>[];

  @override
  Duration get initialDelay => const Duration(milliseconds: 1);

  @override
  Duration get maxDelayNoInternet => const Duration(milliseconds: 5);

  @override
  void printRetries(String message) => messages.add(message);

  @override
  Future<int> reduce() async => state + 1;
}
