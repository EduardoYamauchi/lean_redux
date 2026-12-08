// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// Based upon packages redux by Brian Egan, and flutter_redux by Brian Egan and John Ryan.
// Uses code from package equatable by Felix Angelov.
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

/// Convert the entire [Store] into a [Model]. The [Model] will
/// be used to build a Widget using the [ViewModelBuilder].
typedef StoreConverter<St, Model> = Model Function(Store<St> store);

/// A function that will be run when the [StoreConnector] is initialized (using
/// the [State.initState] method). This can be useful for dispatching actions
/// that fetch data for your Widget when it is first displayed.
typedef OnInitCallback<St> = void Function(Store<St> store);

/// A function that will be run when the StoreConnector is removed from the Widget Tree.
/// It is run in the [State.dispose] method.
/// This can be useful for dispatching actions that remove stale data from your State tree.
typedef OnDisposeCallback<St> = void Function(Store<St> store);

/// A test of whether or not your `converter` or `vm` function should run in
/// response to a State change. For advanced use only.
/// Some changes to the State of your application will mean your `converter`
/// or `vm` function can't produce a useful Model. In these cases, such as when
/// performing exit animations on data that has been removed from your Store,
/// it can be best to ignore the State change while your animation completes.
/// To ignore a change, provide a function that returns true or false. If the
/// returned value is false, the change will be ignored.
/// If you ignore a change, and the framework needs to rebuild the Widget, the
/// `builder` function will be called with the latest Model produced
/// by your `converter` or `vm` functions.
typedef ShouldUpdateModel<St> = bool Function(St state);

/// A function that will be run on state change, before the build method.
/// This function is passed the `Model`, and if `distinct` is `true`,
/// it will only be called if the `Model` changes.
/// This is useful for making calls to other classes, such as a
/// `Navigator` or `TabController`, in response to state changes.
/// It can also be used to trigger an action based on the previous state.
typedef OnWillChangeCallback<St, Model> =
    void Function(
      BuildContext? context,
      Store<St> store,
      Model previousVm,
      Model newVm,
    );

/// A function that will be run on State change, after the build method.
///
/// This function is passed the `Model`, and if `distinct` is `true`,
/// it will only be called if the `Model` changes.
/// This can be useful for running certain animations after the build is complete.
/// Note: Using a [BuildContext] inside this callback can cause problems if
/// the callback performs navigation. For navigation purposes, please use
/// an [OnWillChangeCallback].
typedef OnDidChangeCallback<St, Model> =
    void Function(BuildContext? context, Store<St> store, Model viewModel);

/// A function that will be run after the Widget is built the first time.
/// This function is passed the store and the initial `Model` created by the [vm]
/// or the [converter] function. This can be useful for starting certain animations,
/// such as showing Snackbars, after the Widget is built the first time.
typedef OnInitialBuildCallback<St, Model> =
    void Function(BuildContext? context, Store<St> store, Model viewModel);

/// Build a Widget using the [BuildContext] and [Model].
/// The [Model] is derived from the [Store] using a [StoreConverter].
typedef ViewModelBuilder<Model> =
    Widget Function(BuildContext context, Model vm);

abstract class StoreConnectorInterface<St, Model> {
  VmFactory<St, dynamic, dynamic> Function()? get vm;

  StoreConverter<St, Model>? get converter;

  bool? get distinct;

  OnInitCallback<St>? get onInit;

  OnDisposeCallback<St>? get onDispose;

  bool get rebuildOnChange;

  ShouldUpdateModel<St>? get shouldUpdateModel;

  OnWillChangeCallback<St, Model>? get onWillChange;

  OnDidChangeCallback<St, Model>? get onDidChange;

  OnInitialBuildCallback<St, Model>? get onInitialBuild;

  Object? get debug;
}

/// Build a widget based on the state of the [Store].
///
/// Before the [builder] is run, the [converter] will convert the store into a
/// more specific `Model` tailored to the Widget being built.
///
/// Every time the store changes, the Widget will be rebuilt. As a performance
/// optimization, the Widget can be rebuilt only when the [Model] changes.
/// In order for this to work correctly, you must implement [==] and [hashCode] for
/// the [Model], and set the [distinct] option to true when creating your StoreConnector.
class StoreConnector<St, Model> extends StatefulWidget
    implements StoreConnectorInterface<St, Model> {
  //
  /// Build a Widget using the [BuildContext] and [Model]. The [Model]
  /// is created by the [vm] or [converter] functions.
  final ViewModelBuilder<Model> builder;

  /// Convert the [Store] into a [Model]. The resulting [Model] will be
  /// passed to the [builder] function.
  @override
  final VmFactory<St, dynamic, dynamic> Function()? vm;

  /// Convert the [Store] into a [Model]. The resulting [Model] will be
  /// passed to the [builder] function.
  @override
  final StoreConverter<St, Model>? converter;

  /// When [distinct] is true (the default), the Widget is rebuilt only
  /// when the [Model] changes. In order for this to work correctly, you
  /// must implement [==] and [hashCode] for the [Model].
  @override
  final bool? distinct;

  /// A function that will be run when the StoreConnector is initially created.
  /// It is run in the [State.initState] method.
  /// This can be useful for dispatching actions that fetch data for your Widget
  /// when it is first displayed.
  @override
  final OnInitCallback<St>? onInit;

  /// A function that will be run when the StoreConnector is removed from the
  /// Widget Tree. It is run in the [State.dispose] method.
  /// This can be useful for dispatching actions that remove stale data from your State tree.
  @override
  final OnDisposeCallback<St>? onDispose;

  /// Determines whether the Widget should be rebuilt when the Store emits an onChange event.
  @override
  final bool rebuildOnChange;

  /// A test of whether or not your [vm] or [converter] function should run in
  /// response to a State change. For advanced use only.
  /// Some changes to the State of your application will mean your [vm] or
  /// [converter] function can't produce a useful Model. In these cases, such as
  /// when performing exit animations on data that has been removed from your Store,
  /// it can be best to ignore the State change while your animation completes.
  /// To ignore a change, provide a function that returns true or false.
  /// If the returned value is true, the change will be applied.
  /// If the returned value is false, the change will be ignored.
  /// If you ignore a change, and the framework needs to rebuild the Widget,
  /// the [builder] function will be called with the latest [Model] produced
  /// by your [vm] or [converter] function.
  ///
  /// With [vm], the model is rebuilt from the most recent valid state. A
  /// [converter] reads the store itself, so it can't be given an older state:
  /// an ignored change keeps the previous model instead.
  @override
  final ShouldUpdateModel<St>? shouldUpdateModel;

  /// A function that will be run on State change, before the Widget is built.
  /// This function is passed the `Model`, and if `distinct` is `true`,
  /// it will only be called if the `Model` changes.
  /// This can be useful for imperative calls to things like Navigator, TabController, etc
  @override
  final OnWillChangeCallback<St, Model>? onWillChange;

  /// A function that will be run on State change, after the Widget is built.
  /// This function is passed the `Model`, and if `distinct` is `true`,
  /// it will only be called if the `Model` changes.
  /// This can be useful for running certain animations after the build is complete.
  /// Note: Using a [BuildContext] inside this callback can cause problems if
  /// the callback performs navigation. For navigation purposes, please use [onWillChange].
  @override
  final OnDidChangeCallback<St, Model>? onDidChange;

  /// A function that will be run after the Widget is built the first time.
  /// This function is passed the store and the initial `Model` created by
  /// the `vm` or the `converter` function. This can be useful for starting certain
  /// animations, such as showing snackbars, after the Widget is built the first time.
  @override
  final OnInitialBuildCallback<St, Model>? onInitialBuild;

  /// Pass the parameter `debug: this` to get a more detailed error message.
  @override
  final Object? debug;

  const StoreConnector({
    Key? key,
    required this.builder,
    this.distinct,
    this.vm, // Recommended.
    this.converter, // Can be used instead of `vm`.
    this.debug,
    this.onInit,
    this.onDispose,
    this.rebuildOnChange = true,
    this.shouldUpdateModel,
    this.onWillChange,
    this.onDidChange,
    this.onInitialBuild,
  }) : assert(
         converter == null || vm == null,
         "You can't provide both `converter` and `vm`.",
       ),
       assert(
         converter != null || vm != null,
         "You should provide the `converter` or the `vm` parameter.",
       ),
       super(key: key);

  @override
  State<StoreConnector<St, Model>> createState() =>
      _StoreConnectorState<St, Model>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      FlagProperty('distinct', value: distinct, ifTrue: 'distinct'),
    );
    properties.add(
      FlagProperty(
        'rebuildOnChange',
        value: rebuildOnChange,
        ifFalse: 'no rebuild on change',
      ),
    );
    properties.add(
      DiagnosticsProperty<Object>('debug', debug, defaultValue: null),
    );
  }

  /// This is not used directly by the store, but may be used in tests.
  /// If you have a store and a StoreConnector, and you want its associated
  /// ViewModel, you can do:
  /// `Model viewModel = storeConnector.getLatestModel(store);`
  ///
  /// And if you want to build the widget:
  /// `var widget = (storeConnector as dynamic).builder(context, viewModel);`
  ///
  Model getLatestModel(Store store) {
    //
    // The `vm` parameter is recommended.
    if (vm != null) {
      var factory = vm!();
      internalsVmFactoryInject(factory, store.state, store);
      return internalsVmFactoryFromStore(factory) as Model;
    }
    //
    // The `converter` parameter can be used instead of `vm`.
    else if (converter != null) {
      return converter!(store as Store<St>);
    }
    //
    else {
      throw AssertionError(
        "View-model can't be created. "
        "Please provide the vm or the converter parameter.",
      );
    }
  }
}

/// If the StoreConnector throws an error.
class _ConverterError extends Error {
  final Object? debug;

  /// The error thrown while running the [StoreConnector.converter] function.
  final Object error;

  /// The stacktrace that accompanies the [error]
  @override
  final StackTrace stackTrace;

  /// Creates a ConverterError with the relevant error and stacktrace.
  _ConverterError(this.error, this.stackTrace, this.debug);

  @override
  String toString() {
    return "Error creating the view model"
        "${debug == null ? '' : ' (${debug.runtimeType})'}: "
        "$error\n\n"
        "$stackTrace\n\n";
  }
}

/// Listens to the store directly, without a stream pipeline or a
/// [StreamBuilder], so each connector is one element in the tree, and the
/// inspector shows its view-model.
class _StoreConnectorState<St, Model> extends State<StoreConnector<St, Model>> {
  Store<St>? _currentStore;
  StreamSubscription<St>? _subscription;
  Model? _latestModel;
  _ConverterError? _latestError;

  Store<St> get _store => _currentStore!;

  // If `widget.distinct` was passed, use it. Otherwise, use the store default.
  bool get _distinct => widget.distinct ?? _store.defaultDistinct;

  /// if [StoreConnector.shouldUpdateModel] returns false, we need to know the
  /// most recent VALID state (it was valid when [StoreConnector.shouldUpdateModel]
  /// returned true). We save all valid states into [_mostRecentValidState], and
  /// when we need to use it we put it into [_forceLastValidStreamState].
  St? _mostRecentValidState, _forceLastValidStreamState;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = _storeOf<St>(context, debug: widget.debug);

    if (_currentStore == null) {
      _currentStore = store;
      _init();
    } else if (!identical(store, _currentStore)) {
      _currentStore = store;
      _computeLatestModel();
      _subscribe();
    }
  }

  void _init() {
    if (widget.onInit != null) {
      widget.onInit!(_store);
    }

    _computeLatestModel();
    if (widget.shouldUpdateModel != null) {
      // The initial state has to be valid at this point.
      // This is needed so that the first change
      // can be compared against a baseline.
      _mostRecentValidState = _store.state;
    }

    if ((widget.onInitialBuild != null) && (_latestModel != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onInitialBuild!(
          mounted ? context : null,
          _store,
          _latestModel as Model,
        );
      });
    }

    _subscribe();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    if (widget.onDispose != null) {
      widget.onDispose!(_store);
    }

    super.dispose();
  }

  @override
  void didUpdateWidget(StoreConnector<St, Model> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _computeLatestModel();
    if (widget.rebuildOnChange != oldWidget.rebuildOnChange) _subscribe();
  }

  void _computeLatestModel() {
    try {
      _latestError = null;
      _latestModel = getLatestModel(_forceLastValidStreamState ?? _store.state);
    } catch (error, stacktrace) {
      _latestModel = null;
      _latestError = _ConverterError(error, stacktrace, widget.debug);
    }
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = widget.rebuildOnChange
        ? _store.onChange.listen(_onChange)
        : null;
  }

  /// Runs on each store change: skips the change when nothing this connector
  /// uses changed, then computes the view-model and rebuilds when it changed.
  void _onChange(St state) {
    final Model vm;
    try {
      // This prevents unnecessary calculations of the view-model.
      if (!_stateChanged(state)) return;
      // Discards invalid states.
      if (!_shouldUpdateModel(state)) return;
      // Calculates the view-model using the `vm` or `converter` functions.
      vm = _calculateModel(state);
      if (!_whereDistinct(vm)) return;
    } catch (error, stackTrace) {
      _handleError(error, stackTrace);
      return;
    }
    _handleData(vm);
  }

  // This prevents unnecessary calculations of the view-model.
  bool _stateChanged(St state) {
    return !identical(_mostRecentValidState, _store.state) ||
        _actionsInProgressHaveChanged();
  }

  /// Used by [_actionsInProgressHaveChanged].
  Set<ReduxAction<St>> _lastActionsInProgress =
      HashSet<ReduxAction<St>>.identity();

  /// Returns true if the actions in progress have changed since the last time we checked.
  bool _actionsInProgressHaveChanged() {
    if (_store.actionsInProgressEqualTo(_lastActionsInProgress)) {
      return false;
    } else {
      _lastActionsInProgress = _store.copyActionsInProgress();
      return true;
    }
  }

  // If `shouldUpdateModel` is provided, it will calculate if the STORE state contains
  // a valid state which may be used to calculate the view-model. If this is not the
  // case, we revert to the last known valid state, which may be a STORE state or a
  // STREAM state. Note the view-model is always calculated from the STORE state,
  // which is always the same or more recent than the STREAM state. We could greatly
  // simplify all of this if the view-model used the STREAM state. However, this would
  // mean some small delay in the UI, and there is also the problem that the converter
  // parameter uses the STORE.
  bool _shouldUpdateModel(St state) {
    if (widget.shouldUpdateModel == null) {
      return true;
    } else {
      _forceLastValidStreamState = null;
      bool ifStoreHasValidModel = widget.shouldUpdateModel!(_store.state);
      if (ifStoreHasValidModel) {
        _mostRecentValidState = _store.state;
        return true;
      }
      //
      else {
        //
        bool ifStreamHasValidModel = widget.shouldUpdateModel!(state);
        if (ifStreamHasValidModel) {
          _mostRecentValidState = state;
          return false;
        } else {
          if (identical(state, _store.state)) {
            _forceLastValidStreamState = _mostRecentValidState;
          }
        }
      }

      // A converter reads the store, which holds the invalid state, so
      // rebuilding would show it. Keep the previous model instead.
      return (_forceLastValidStreamState != null) && (widget.converter == null);
    }
  }

  Model _calculateModel(St state) =>
      getLatestModel(_forceLastValidStreamState ?? _store.state);

  bool _whereDistinct(Model? vm) {
    if (_distinct) {
      bool isDistinct = _isDistinct(vm);

      _observeWithTheModelObserver(
        modelPrevious: _latestModel,
        modelCurrent: vm,
        isDistinct: isDistinct,
      );

      return isDistinct;
    } else {
      return true;
    }
  }

  bool _isDistinct(Model? vm) => vm != _latestModel;

  void _handleData(Model vm) {
    //
    if (!_distinct) {
      _observeWithTheModelObserver(
        modelPrevious: _latestModel,
        modelCurrent: vm,
        isDistinct: _distinct,
      );
    }

    _latestError = null;

    if ((widget.onWillChange != null) && (_latestModel != null)) {
      widget.onWillChange!(
        mounted ? context : null,
        _store,
        _latestModel as Model,
        vm,
      );
    }

    _latestModel = vm;

    if ((widget.onDidChange != null) && (_latestModel != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onDidChange!(
          mounted ? context : null,
          _store,
          _latestModel as Model,
        );
      });
    }

    if (mounted) setState(() {});
  }

  // If the view-model construction failed.
  void _handleError(Object error, StackTrace stackTrace) {
    _latestModel = null;
    _latestError = _ConverterError(error, stackTrace, widget.debug);
    if (mounted) setState(() {});
  }

  // If there is a ModelObserver, observe.
  // Note: This observer is only useful for tests.
  void _observeWithTheModelObserver<M>({
    required M? modelPrevious,
    required M? modelCurrent,
    required bool isDistinct,
  }) {
    try {
      _store.modelObserver?.observe(
        modelPrevious: modelPrevious,
        modelCurrent: modelCurrent,
        isDistinct: isDistinct,
        storeConnector: widget,
        reduceCount: _store.reduceCount,
        dispatchCount: _store.dispatchCount,
      );
    } catch (error, stackTrace) {
      // The errorObserver should never throw. However, if it does, print the error.
      _throws(
        "Method 'ModelObserver.observe()' has thrown an error",
        error,
        stackTrace,
      );
    }
  }

  /// Throws the error after an asynchronous gap.
  void _throws(String errorMsg, Object? error, StackTrace stackTrace) {
    Future(() {
      Error.throwWithStackTrace(
        (error == null) ? errorMsg : "$errorMsg:\n  $error",
        stackTrace,
      );
    });
  }

  /// The StoreConnector needs the converter or vm parameter (only one of them):
  /// 1) Converter gets the `store`.
  /// 2) Vm gets `state` and `dispatch`, so it's easier to use.
  ///
  Model getLatestModel(St state) {
    //
    // The `vm` parameter is recommended.
    if (widget.vm != null) {
      var factory = widget.vm!();
      internalsVmFactoryInject(factory, state, _store);
      return internalsVmFactoryFromStore(factory) as Model;
    }
    //
    // The `converter` parameter can be used instead of `vm`.
    else if (widget.converter != null) {
      return widget.converter!(_store);
    }
    //
    else {
      throw AssertionError(
        "View-model can't be created. "
        "Please provide vm or converter parameter.",
      );
    }
  }

  @override
  Widget build(BuildContext context) => (_latestError != null)
      ? throw _latestError!
      : widget.builder(context, _latestModel as Model);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Model>('vm', _latestModel));
    final vm = _latestModel;
    if (vm is Vm) {
      properties.add(IterableProperty<Object?>('vm.equals', vm.equals));
    }
    properties.add(
      DiagnosticsProperty<Object>(
        'error',
        _latestError?.error,
        defaultValue: null,
      ),
    );
  }
}

/// Provides a Redux [Store] to the widgets below it. Put it above your
/// `MaterialApp`.
///
/// It does one thing: it gives the store to the [StoreConnector]s below it.
/// Widgets don't read the state or dispatch actions on their own. A
/// [StoreConnector] builds a view-model with a [VmFactory], and passes its data
/// and callbacks to a widget that only displays them:
///
/// ```dart
/// class CounterConnector extends StatelessWidget {
///   const CounterConnector({super.key});
///
///   @override
///   Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
///         vm: _Factory.new,
///         builder: (context, vm) => CounterWidget(
///           counter: vm.counter,
///           onIncrement: vm.onIncrement,
///         ),
///       );
/// }
/// ```
class StoreProvider<St> extends InheritedWidget {
  final Store<St> _store;

  const StoreProvider({
    super.key,
    required Store<St> store,
    required super.child,
  }) : _store = store;

  @override
  bool updateShouldNotify(StoreProvider<St> oldWidget) {
    // Only notify dependents if the store instance changes,
    // not on every state change within the store.
    return _store != oldWidget._store;
  }

  /// Shows the store in the Flutter inspector: the current state, the actions
  /// running and the counters. Read when the inspector asks, so it costs
  /// nothing until then, and nothing in release builds.
  ///
  /// The state shows as its `toString()`. To expand its fields in the
  /// inspector, mix [Diagnosticable] into your state classes and add the
  /// fields in [Diagnosticable.debugFillProperties].
  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<St>('state', _store.state));
    properties.add(
      IterableProperty<String>(
        'actionsInProgress',
        _store.actionsInProgress().map((a) => a.runtimeType.toString()),
        ifEmpty: 'none',
      ),
    );
    properties.add(IntProperty('dispatchCount', _store.dispatchCount));
    properties.add(IntProperty('reduceCount', _store.reduceCount));
    properties.add(
      DiagnosticsProperty<DateTime>('stateTimestamp', _store.stateTimestamp),
    );
  }
}

/// The store of the nearest [StoreProvider] above [context].
Store<St> _storeOf<St>(BuildContext context, {Object? debug}) {
  final StoreProvider<St>? provider = context
      .dependOnInheritedWidgetOfExactType<StoreProvider<St>>();

  if (provider == null) {
    throw _exceptionForWrongStoreType(StoreProvider<St>, debug: debug);
  }

  return provider._store;
}

StoreException _exceptionForWrongStoreType(Type type, {Object? debug}) {
  return StoreException(
    '''Error: No $type found. (debug info: ${debug.runtimeType})

    To fix, please try:
  
  * Wrapping your MaterialApp with the StoreProvider<St>, rather than an individual Route
  * Providing full type information to your Store<St>, StoreProvider<St> and StoreConnector<St, Model>
  * Ensure you are using consistent and complete imports. E.g. always use `import 'package:my_app/app_state.dart';
      ''',
  );
}
