import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'fake_number_api.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<AppState> store;

/// This example shows how to use [WaitAction] in advanced ways.
/// For this to work, the [AppState] must have a [wait] field of type [Wait],
/// and this field must be in the [AppState.copy] method as a named parameter.
///
/// 10 buttons are shown. When a button is clicked it will be
/// replaced by a downloaded text description. Each button shows a progress
/// indicator while its description is downloading. The screen title shows
/// the text "Downloading..." if any of the buttons is currently downloading.
///
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(initialState: state);
  runApp(const MyApp());
}

/// The app state contains a [wait] object of type [Wait].
@immutable
class AppState {
  final Map<int, String> descriptions;
  final Wait wait;

  const AppState({required this.descriptions, required this.wait});

  /// The copy method has a named [wait] parameter of type [Wait].
  AppState copy({Map<int, String>? descriptions, Wait? wait}) => AppState(
    descriptions: descriptions ?? this.descriptions,
    wait: wait ?? this.wait,
  );

  /// The [wait] parameter is instantiated to `Wait()`.
  static AppState initialState() =>
      AppState(descriptions: const {}, wait: Wait());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          descriptions == other.descriptions &&
          wait == other.wait;

  @override
  int get hashCode => descriptions.hashCode ^ wait.hashCode;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: const MaterialApp(home: MyHomePageConnector()),
  );
}

/// This action downloads the description of the number [index].
class GetDescriptionAction extends ReduxAction<AppState> {
  final int index;

  GetDescriptionAction(this.index);

  @override
  Future<AppState> reduce() async {
    String description = await fetchNumberFact(index);
    await Future.delayed(const Duration(seconds: 2)); // Adds some more delay.

    Map<int, String> newDescriptions = Map.of(state.descriptions);
    newDescriptions[index] = description;

    return state.copy(descriptions: newDescriptions);
  }

  // The wait starts here. We use the index as a wait-flag reference.
  @override
  void before() => dispatch(WaitAction.add(index));

  // The wait ends here. We remove the index from the wait-flag references.
  @override
  void after() => dispatch(WaitAction.remove(index));
}

/// This widget is a connector. It connects the store to the page dumb-widget.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _PageVm>(
      vm: _PageFactory.new,
      builder: (BuildContext context, _PageVm vm) =>
          MyHomePage(waiting: vm.waiting),
    );
  }
}

/// Factory that creates a view-model for the page StoreConnector.
class _PageFactory extends VmFactory<AppState, MyHomePageConnector, _PageVm> {
  @override
  _PageVm fromStore() => _PageVm(
    /// If there is any waiting, `state.wait.isWaitingAny` will return true.
    waiting: state.wait.isWaitingAny,
  );
}

/// The view-model holds the part of the Store state the page needs.
class _PageVm extends Vm {
  _PageVm({required this.waiting}) : super(equals: [waiting]);

  final bool waiting;
}

/// This widget is a connector. It connects the store to the item dumb-widget
/// of the given [index].
class MyItemConnector extends StatelessWidget {
  const MyItemConnector({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _ItemVm>(
      // This factory needs the connector's index, so it gets `this`.
      vm: () => _ItemFactory(this),
      builder: (BuildContext context, _ItemVm vm) => MyItem(
        index: index,
        description: vm.description,
        waiting: vm.waiting,
        onGetDescription: vm.onGetDescription,
      ),
    );
  }
}

/// Factory that creates a view-model for the item StoreConnector.
class _ItemFactory extends VmFactory<AppState, MyItemConnector, _ItemVm> {
  _ItemFactory(super.connector);

  @override
  _ItemVm fromStore() => _ItemVm(
    description: state.descriptions[connector.index] ?? "",

    /// If index is waiting, `state.wait.isWaiting(index)` returns true.
    waiting: state.wait.isWaiting(connector.index),

    onGetDescription: () => dispatch(GetDescriptionAction(connector.index)),
  );
}

/// The view-model holds the part of the Store state the item needs.
class _ItemVm extends Vm {
  _ItemVm({
    required this.description,
    required this.waiting,
    required this.onGetDescription,
  }) : super(equals: [description, waiting]);

  final String description;
  final bool waiting;
  final VoidCallback onGetDescription;
}

class MyItem extends StatelessWidget {
  const MyItem({
    super.key,
    required this.index,
    required this.description,
    required this.waiting,
    required this.onGetDescription,
  });

  final int index;
  final String description;
  final bool waiting;
  final VoidCallback onGetDescription;

  @override
  Widget build(BuildContext context) {
    Widget contents;

    if (waiting) {
      contents = _progressIndicator();
    } else if (description.isNotEmpty) {
      contents = _indexDescription();
    } else {
      contents = _button();
    }

    return SizedBox(height: 70, child: Center(child: contents));
  }

  MaterialButton _button() => MaterialButton(
    color: Colors.blue,
    onPressed: onGetDescription,
    child: Text(
      "CLICK $index",
      style: const TextStyle(fontSize: 15),
      textAlign: TextAlign.center,
    ),
  );

  Text _indexDescription() => Text(
    description,
    style: const TextStyle(fontSize: 15),
    textAlign: TextAlign.center,
  );

  CircularProgressIndicator _progressIndicator() =>
      const CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
      );
}

/// The page dumb-widget. Each item of the list is an independent connector,
/// so that only the item that changed is rebuilt.
class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key, required this.waiting});

  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          waiting ? "Downloading..." : "Advanced WaitAction Example 1",
        ),
      ),
      body: ListView.builder(
        itemCount: 10,
        itemBuilder: (context, index) => MyItemConnector(index: index),
      ),
    );
  }
}
