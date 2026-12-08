import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'fake_number_api.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<AppState> store;

/// This example shows a List of number descriptions.
/// Scrolling to the bottom of the list will async load the next 20 elements.
/// Scrolling past the top of the list (pull to refresh) will use
/// `dispatchAndWait` to dispatch an action, and get a future that tells a
/// `RefreshIndicator` when the action completes.
///
/// `IsLoadingAction` prevents the user to load more while the async loading action is running.
///
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(
    initialState: state,
    actionObservers: [Log<AppState>.printer()],
    modelObserver: DefaultModelObserver(),
  );
  runApp(const MyApp());
}

@immutable
class AppState {
  final List<String> numTrivia;
  final bool isLoading;

  const AppState({required this.numTrivia, required this.isLoading});

  AppState copy({List<String>? numTrivia, bool? isLoading}) => AppState(
    numTrivia: numTrivia ?? this.numTrivia,
    isLoading: isLoading ?? this.isLoading,
  );

  static AppState initialState() =>
      const AppState(numTrivia: <String>[], isLoading: false);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          numTrivia == other.numTrivia &&
          isLoading == other.isLoading;

  @override
  int get hashCode => numTrivia.hashCode ^ isLoading.hashCode;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: const MaterialApp(home: MyHomePageConnector()),
  );
}

/// This action loads the next 20 number descriptions, and appends them to the list.
class LoadMoreAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    final from = state.numTrivia.length;
    final more = await fetchNumberFacts(from, from + 19);
    return state.copy(numTrivia: [...state.numTrivia, ...more]);
  }

  @override
  void before() => dispatch(IsLoadingAction(true));

  @override
  void after() => dispatch(IsLoadingAction(false));
}

/// This action replaces the list with the first 20 number descriptions.
class RefreshAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    return state.copy(numTrivia: await fetchNumberFacts(0, 19));
  }

  @override
  void before() => dispatch(IsLoadingAction(true));

  @override
  void after() => dispatch(IsLoadingAction(false));
}

class IsLoadingAction extends ReduxAction<AppState> {
  IsLoadingAction(this.val);

  final bool val;

  @override
  AppState reduce() => state.copy(isLoading: val);
}

/// This widget is a connector. It connects the store to the dumb-widget.
/// When it's first created, it dispatches a [RefreshAction] to load the list.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Vm>(
      debug: this,
      vm: _Factory.new,
      onInit: (store) => store.dispatch(RefreshAction()),
      builder: (BuildContext context, _Vm vm) => MyHomePage(
        numTrivia: vm.numTrivia,
        isLoading: vm.isLoading,
        loadMore: vm.loadMore,
        onRefresh: vm.onRefresh,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    numTrivia: state.numTrivia,
    isLoading: state.isLoading,
    loadMore: () => dispatch(LoadMoreAction()),
    // The future returned by `dispatchAndWait` completes when the action
    // finishes, which is what the RefreshIndicator needs.
    onRefresh: () => dispatchAndWait(RefreshAction()),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.numTrivia,
    required this.isLoading,
    required this.loadMore,
    required this.onRefresh,
  }) : super(equals: [numTrivia, isLoading]);

  final List<String> numTrivia;
  final bool isLoading;
  final VoidCallback loadMore;
  final Future<void> Function() onRefresh;
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({
    super.key,
    required this.numTrivia,
    required this.isLoading,
    required this.loadMore,
    required this.onRefresh,
  });

  final List<String> numTrivia;
  final bool isLoading;
  final VoidCallback loadMore;
  final Future<void> Function() onRefresh;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  late ScrollController _controller;

  @override
  void initState() {
    _controller = ScrollController()
      ..addListener(() {
        if (!widget.isLoading &&
            _controller.position.maxScrollExtent ==
                _controller.position.pixels) {
          widget.loadMore();
        }
      });
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dispatch Future Example')),
      body: (widget.numTrivia.isEmpty)
          ? Container()
          : RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: ListView.builder(
                controller: _controller,
                itemCount: widget.numTrivia.length,
                itemBuilder: (context, index) => ListTile(
                  leading: CircleAvatar(child: Text(index.toString())),
                  title: Text(widget.numTrivia[index]),
                ),
              ),
            ),
    );
  }
}
