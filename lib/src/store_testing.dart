part of 'store.dart';

/// Members of [Store] that only tests need.
///
/// Import them from `package:lean_redux/testing.dart`. App code dispatches
/// with [Store.dispatch] and [Store.dispatchAndWait] only.
///
/// ```dart
/// import 'package:lean_redux/testing.dart';
///
/// test('loads the user', () async {
///   final store = Store<AppState>(initialState: AppState.initial());
///   store.dispatch(LoadUserAction());
///   await store.waitActions(types: [LoadUserAction]);
///   expect(store.state.user, isNotNull);
/// });
/// ```
extension StoreTesting<St> on Store<St> {
  /// Dispatches a sync action and returns its status.
  ///
  /// Throws a [StoreException] if the action is async.
  ActionStatus dispatchSync(ReduxAction<St> action, {bool notify = true}) =>
      _dispatchSync(action, notify: notify);

  /// Dispatches all [actions] in parallel and returns the same list, so you
  /// can create them inline and still read them afterwards.
  List<ReduxAction<St>> dispatchAll(
    List<ReduxAction<St>> actions, {
    bool notify = true,
  }) {
    for (var action in actions) {
      dispatch(action, notify: notify);
    }
    return actions;
  }

  /// Dispatches all [actions] in parallel and returns a Future that completes
  /// with the same list once all of them finish.
  Future<List<ReduxAction<St>>> dispatchAndWaitAll(
    List<ReduxAction<St>> actions, {
    bool notify = true,
  }) async {
    await Future.wait([
      for (var action in actions) dispatchAndWait(action, notify: notify),
    ]);
    return actions;
  }

  /// Dispatches [action], waits for it to finish, and then waits until no
  /// action at all is in progress. Useful when the action starts others that
  /// it doesn't wait for.
  Future<ActionStatus> dispatchAndWaitAllActions(
    ReduxAction<St> action, {
    bool notify = true,
    int? timeoutMillis,
  }) async {
    var status = await dispatchAndWait(action, notify: notify);
    await waitActions(completeImmediately: true, timeoutMillis: timeoutMillis);
    return status;
  }

  /// Returns a Future that completes when [condition] is true for the state.
  ///
  /// It completes with the action whose state change made the condition
  /// true, or with `null` if the condition was already true. Pass
  /// `completeImmediately: false` to get a [StoreException] in that case
  /// instead.
  ///
  /// The Future fails with a [TimeoutException] after [timeoutMillis], which
  /// defaults to [Store.defaultTimeoutMillis] (10 minutes). Pass -1 for no
  /// timeout.
  ///
  /// ```dart
  /// store.dispatch(ChangeNameAction('Bill'));
  /// var action = await store.waitCondition((state) => state.name == 'Bill');
  /// expect(action, isA<ChangeNameAction>());
  /// ```
  Future<ReduxAction<St>?> waitCondition(
    bool Function(St state) condition, {
    bool completeImmediately = true,
    int? timeoutMillis,
  }) {
    if (condition(_state)) {
      if (completeImmediately) return Future.value(null);
      throw StoreException(
        "Awaited state condition was already true, "
        "and the future completed immediately.",
      );
    }

    var completer = Completer<ReduxAction<St>?>();
    _stateConditionCompleters[condition] = completer;

    int timeout = timeoutMillis ?? Store.defaultTimeoutMillis;
    if (timeout < 0) return completer.future;

    return completer.future.timeout(
      Duration(milliseconds: timeout),
      onTimeout: () {
        _stateConditionCompleters.remove(condition);
        throw TimeoutException(null, Duration(milliseconds: timeout));
      },
    );
  }

  /// Returns a Future that completes when actions stop being in progress:
  ///
  /// - With [actions], when none of those action objects is in progress.
  /// - With [types], when no action of those exact types is in progress.
  /// - With both, when both are true.
  /// - With neither (or empty lists), when no action at all is in progress.
  ///
  /// It completes with the action whose end met the condition. If the
  /// condition is already true when you call it, it throws a
  /// [StoreException], because that usually means the test waits for the
  /// wrong thing. Pass `completeImmediately: true` to get `null` instead.
  ///
  /// The Future fails with a [TimeoutException] after [timeoutMillis], which
  /// defaults to [Store.defaultTimeoutMillis] (10 minutes). Pass -1 for no
  /// timeout.
  ///
  /// ```dart
  /// var buy = BuyAction('IBM');
  /// var sell = SellAction('TSLA');
  /// store.dispatch(buy);
  /// store.dispatch(sell);
  /// await store.waitActions(actions: [buy, sell]);
  ///
  /// store.dispatch(LoadPricesAction());
  /// await store.waitActions(types: [LoadPricesAction]);
  ///
  /// store.dispatch(StartAppAction());
  /// await store.waitActions();
  /// ```
  Future<ReduxAction<St>?> waitActions({
    List<ReduxAction<St>>? actions,
    List<Type>? types,
    bool completeImmediately = false,
    int? timeoutMillis,
  }) {
    final hasActions = actions != null && actions.isEmpty == false;
    final hasTypes = types != null && types.isEmpty == false;

    bool isDone(Set<ReduxAction<St>> inProgress) {
      if (!hasActions && !hasTypes) return inProgress.isEmpty;
      if (hasActions && actions.any(inProgress.contains)) return false;
      if (hasTypes &&
          inProgress.any((action) => types.contains(action.runtimeType))) {
        return false;
      }
      return true;
    }

    return _waitActionCondition(
      (inProgress, triggerAction) => isDone(inProgress),
      completeImmediately: completeImmediately,
      completedErrorMessage: (!hasActions && !hasTypes)
          ? "No actions were in progress"
          : "None of the awaited actions were in progress",
      timeoutMillis: timeoutMillis,
    ).then((result) => result.$2);
  }

  Future<(Set<ReduxAction<St>>, ReduxAction<St>?)> _waitActionCondition(
    bool Function(Set<ReduxAction<St>> actions, ReduxAction<St>? triggerAction)
    condition, {
    required bool completeImmediately,
    required String completedErrorMessage,
    int? timeoutMillis,
  }) {
    if (condition(actionsInProgress(), null)) {
      if (completeImmediately) {
        return Future.value((actionsInProgress(), null));
      }
      throw StoreException(
        "$completedErrorMessage, and the future completed immediately.",
      );
    }

    var completer = Completer<(Set<ReduxAction<St>>, ReduxAction<St>?)>();
    _actionConditionCompleters[condition] = completer;

    int timeout = timeoutMillis ?? Store.defaultTimeoutMillis;
    if (timeout < 0) return completer.future;

    return completer.future.timeout(
      Duration(milliseconds: timeout),
      onTimeout: () {
        _actionConditionCompleters.remove(condition);
        throw TimeoutException(null, Duration(milliseconds: timeout));
      },
    );
  }

  /// The info of each reduce, for [StoreTester]. Empty unless the store was
  /// created with a `testInfoPrinter`, or [initTestInfoController] was
  /// called.
  Stream<TestInfo<St>> get onReduce =>
      _testInfoController?.stream ?? Stream<TestInfo<St>>.empty();

  /// The printer passed to the store, or set with [initTestInfoPrinter].
  TestInfoPrinter? get testInfoPrinter => _testInfoPrinter;

  /// Turns on [onReduce], if not already.
  void initTestInfoController() {
    _testInfoController ??= StreamController.broadcast(sync: false);
  }

  /// Sets the printer that gets the [TestInfo] of each reduce, and turns on
  /// [onReduce].
  void initTestInfoPrinter(TestInfoPrinter testInfoPrinter) {
    _testInfoPrinter = testInfoPrinter;
    initTestInfoController();
  }

  /// Returns a [ConnectorTester] to run the `onInit`, `onDispose` and
  /// `onWillChange` callbacks of a [StoreConnector] without building it.
  ///
  /// ```dart
  /// // MyConnector's StoreConnector dispatches LoadAction in its onInit.
  /// var connectorTester = store.getConnectorTester(MyConnector());
  /// connectorTester.runOnInit();
  /// await store.waitActions(types: [LoadAction]);
  /// ```
  ConnectorTester<St, Model> getConnectorTester<Model>(
    StatelessWidget widgetConnector,
  ) => ConnectorTester<St, Model>(this, widgetConnector);
}
