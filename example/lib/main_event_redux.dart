import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'fake_number_api.dart';

// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

late Store<AppState> store;

/// This example shows a text-field, and two buttons.
/// When the first button is tapped, an async process downloads
/// some text from the internet and puts it in the text-field.
/// When the second button is tapped, the text-field is cleared.
///
/// This is meant to demonstrate the use of "events" to change
/// a controller state.
///
/// It also demonstrates the use of an abstract class [BarrierAction]
/// to override the action's before() and after() methods.
///
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(initialState: state);
  runApp(const MyApp());
}

/// The app state, which in this case is a counter, a waiting flag, and two events.
@immutable
class AppState {
  final int counter;
  final bool waiting;
  final Event clearTextEvt;
  final Event<String> changeTextEvt;

  const AppState({
    required this.counter,
    required this.waiting,
    required this.clearTextEvt,
    required this.changeTextEvt,
  });

  AppState copy({
    int? counter,
    bool? waiting,
    Event? clearTextEvt,
    Event<String>? changeTextEvt,
  }) => AppState(
    counter: counter ?? this.counter,
    waiting: waiting ?? this.waiting,
    clearTextEvt: clearTextEvt ?? this.clearTextEvt,
    changeTextEvt: changeTextEvt ?? this.changeTextEvt,
  );

  static AppState initialState() => AppState(
    counter: 0,
    waiting: false,
    clearTextEvt: Event.spent(),
    changeTextEvt: Event<String>.spent(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          counter == other.counter &&
          waiting == other.waiting;

  @override
  int get hashCode => counter.hashCode ^ waiting.hashCode;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: const MaterialApp(home: MyHomePageConnector()),
  );
}

/// This action orders the text-controller to clear.
class ClearTextAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => state.copy(clearTextEvt: Event());
}

/// Actions that extend [BarrierAction] show a modal barrier while their async processes run.
abstract class BarrierAction extends ReduxAction<AppState> {
  @override
  void before() => dispatch(_WaitAction(true));

  @override
  void after() => dispatch(_WaitAction(false));
}

class _WaitAction extends ReduxAction<AppState> {
  final bool waiting;

  _WaitAction(this.waiting);

  @override
  AppState reduce() => state.copy(waiting: waiting);
}

/// This action downloads some new text, and then creates an event
/// that tells the text-controller to display that new text.
class ChangeTextAction extends BarrierAction {
  @override
  Future<AppState> reduce() async {
    String newText = await fetchNumberFact(state.counter);
    return state.copy(
      counter: state.counter + 1,
      changeTextEvt: Event<String>(newText),
    );
  }
}

/// This widget is a connector. It connects the store to the dumb-widget.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Vm>(
      vm: _Factory.new,
      builder: (BuildContext context, _Vm vm) => MyHomePage(
        waiting: vm.waiting,
        clearTextEvt: vm.clearTextEvt,
        changeTextEvt: vm.changeTextEvt,
        onClear: vm.onClear,
        onChange: vm.onChange,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    waiting: state.waiting,
    clearTextEvt: state.clearTextEvt,
    changeTextEvt: state.changeTextEvt,
    onClear: () => dispatch(ClearTextAction()),
    onChange: () => dispatch(ChangeTextAction()),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
/// The events are plain data: the dumb-widget consumes them.
class _Vm extends Vm {
  _Vm({
    required this.waiting,
    required this.clearTextEvt,
    required this.changeTextEvt,
    required this.onClear,
    required this.onChange,
  }) : super(equals: [waiting, clearTextEvt, changeTextEvt]);

  final bool waiting;
  final Event clearTextEvt;
  final Event<String> changeTextEvt;
  final VoidCallback onClear;
  final VoidCallback onChange;
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({
    super.key,
    required this.waiting,
    required this.clearTextEvt,
    required this.changeTextEvt,
    required this.onClear,
    required this.onChange,
  });

  final bool waiting;
  final Event clearTextEvt;
  final Event<String> changeTextEvt;
  final VoidCallback onClear;
  final VoidCallback onChange;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final TextEditingController controller = TextEditingController();

  @override
  void didUpdateWidget(MyHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    consumeEvents();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void consumeEvents() {
    if (widget.clearTextEvt.consume()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) controller.clear();
      });
    }

    String? newText = widget.changeTextEvt.consume();
    if (newText != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          controller.value = controller.value.copyWith(text: newText);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(title: const Text('Event Example')),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('This is a TextField. Click to edit it:'),
                TextField(controller: controller),
                const SizedBox(height: 20),
                FloatingActionButton(
                  onPressed: widget.onChange,
                  child: const Text("Change"),
                ),
                const SizedBox(height: 20),
                FloatingActionButton(
                  onPressed: widget.onClear,
                  child: const Text("Clear"),
                ),
              ],
            ),
          ),
        ),
        if (widget.waiting)
          ModalBarrier(color: Colors.red.withValues(alpha: 0.4)),
      ],
    );
  }
}
