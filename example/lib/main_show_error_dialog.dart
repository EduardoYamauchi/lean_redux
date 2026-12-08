// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux
import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

late Store<AppState> store;

/// This example lets you enter a name and click save.
/// If the name has less than 4 chars, an error dialog will be shown.
///
/// The error text of the failed action is also shown in red below the
/// text-field. The view-model reads it with `isFailed` and `exceptionFor`,
/// and clears it with `clearExceptionFor`.
///
void main() {
  var state = AppState.initialState();
  store = Store<AppState>(initialState: state);
  runApp(const MyApp());
}

/// The app state, which in this case is the user name.
@immutable
class AppState {
  final String name;

  const AppState({required this.name});

  AppState copy({String? name}) => AppState(name: name ?? this.name);

  static AppState initialState() => const AppState(name: "");

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppState &&
          runtimeType == other.runtimeType &&
          name == other.name;

  @override
  int get hashCode => name.hashCode;
}

/// To display errors, put the [UserExceptionDialog] below [StoreProvider] and [MaterialApp].
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => StoreProvider<AppState>(
    store: store,
    child: MaterialApp(
      home: UserExceptionDialog<AppState>(child: const MyHomePageConnector()),
    ),
  );
}

/// This action saves the user name. It fails if the name is too short.
class SaveUserAction extends ReduxAction<AppState> {
  final String name;

  SaveUserAction(this.name);

  @override
  AppState reduce() {
    print("Saving '$name'.");

    if (name.length < 4) {
      throw const UserException(
        "Name needs 4 letters or more.",
        errorText: 'At least 4 letters.',
      );
    }

    return state.copy(name: name);
  }

  @override
  Object wrapError(error, stackTrace) => //
  const UserException(
    "Save failed",
  ).addCause(error).addCallbacks(onOk: () => print("Dialog was dismissed."));
  // Note we could also have a CANCEL button here:
  // .addCallbacks(onOk: ..., onCancel: () => print("CANCEL pressed, or dialog dismissed."));
}

/// This widget is a connector. It connects the store to the dumb-widget.
class MyHomePageConnector extends StatelessWidget {
  const MyHomePageConnector({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreConnector<AppState, _Vm>(
      vm: _Factory.new,
      builder: (BuildContext context, _Vm vm) => MyHomePage(
        name: vm.name,
        errorText: vm.errorText,
        onSaveName: vm.onSaveName,
        onClearError: vm.onClearError,
      ),
    );
  }
}

/// Factory that creates a view-model for the StoreConnector.
class _Factory extends VmFactory<AppState, MyHomePageConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    name: state.name,
    // If the save failed, this is the error text to show in red.
    errorText: isFailed(SaveUserAction)
        ? exceptionFor(SaveUserAction)?.errorText
        : null,
    onSaveName: (String name) => dispatch(SaveUserAction(name)),
    onClearError: () => clearExceptionFor(SaveUserAction),
  );
}

/// The view-model holds the part of the Store state the dumb-widget needs.
class _Vm extends Vm {
  _Vm({
    required this.name,
    required this.errorText,
    required this.onSaveName,
    required this.onClearError,
  }) : super(equals: [name, errorText]);

  final String name;
  final String? errorText;
  final ValueChanged<String> onSaveName;
  final VoidCallback onClearError;
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({
    super.key,
    required this.name,
    required this.errorText,
    required this.onSaveName,
    required this.onClearError,
  });

  final String name;
  final String? errorText;
  final ValueChanged<String> onSaveName;
  final VoidCallback onClearError;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final TextEditingController controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? errorText = widget.errorText;

    return Scaffold(
      appBar: AppBar(title: const Text('Show Error Dialog Example')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Type a name and save:\n(See error if less than 4 chars)',
                textAlign: TextAlign.center,
              ),
              //
              TextField(
                controller: controller,
                onChanged: (text) {
                  // This is optional, as the exception is already cleared when the
                  // action dispatches again. Comment it out to see the difference.
                  if (text.length >= 4) widget.onClearError();
                },
                onSubmitted: widget.onSaveName,
              ),
              const SizedBox(height: 30),
              //
              // If the save failed, show the error message in red text.
              if (errorText != null)
                Text(errorText, style: const TextStyle(color: Colors.red)),
              //
              Text('Current Name: ${widget.name}'),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => widget.onSaveName(controller.text),
        child: const Text("Save"),
      ),
    );
  }
}
