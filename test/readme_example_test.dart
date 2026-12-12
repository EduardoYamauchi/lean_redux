// Keeps the README honest: the code here is the code shown in README.md.
// If you change an example there, change it here too.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/local_json_persist.dart';
import 'package:lean_redux/local_persist.dart';
import 'package:lean_redux/testing.dart';

// ---- Quick start --------------------------------------------------------

@immutable
class AppState {
  const AppState({this.counter = 0, this.description = ''});

  final int counter;
  final String description;

  AppState copy({int? counter, String? description}) => AppState(
    counter: counter ?? this.counter,
    description: description ?? this.description,
  );
}

class IncrementAction extends ReduxAction<AppState> {
  @override
  AppState reduce() => state.copy(counter: state.counter + 1);
}

class LoadDescriptionAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    final text = await fetchDescription(state.counter); // Your own API call.
    return state.copy(description: text);
  }
}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => CounterWidget(
      counter: vm.counter,
      description: vm.description,
      isLoading: vm.isLoading,
      error: vm.error,
      onIncrement: vm.onIncrement,
    ),
  );
}

class _Factory extends VmFactory<AppState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    description: state.description,
    isLoading: isWaiting(LoadDescriptionAction),
    error: exceptionFor(LoadDescriptionAction)?.message,
    onIncrement: () {
      dispatch(IncrementAction());
      dispatch(LoadDescriptionAction());
    },
  );
}

class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.description,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
  }) : super(equals: [counter, description, isLoading, error]);

  final int counter;
  final String description;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;
}

class CounterWidget extends StatelessWidget {
  const CounterWidget({
    super.key,
    required this.counter,
    required this.description,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
  });

  final int counter;
  final String description;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('$counter'),
        if (isLoading)
          const CircularProgressIndicator()
        else
          Text(error ?? description),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: onIncrement,
      child: const Icon(Icons.add),
    ),
  );
}

// ---- Errors -------------------------------------------------------------

class SaveNameAction extends ReduxAction<AppState> {
  SaveNameAction(this.name);
  final String name;

  @override
  AppState reduce() {
    if (name.isEmpty) throw const UserException('Name is required');
    return state.copy(description: name);
  }
}

// Not shown in the README: a connector, so the test can tap a button that
// dispatches SaveNameAction.
class SaveConnector extends StatelessWidget {
  const SaveConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _SaveVm>(
    vm: _SaveFactory.new,
    builder: (context, vm) => Scaffold(
      body: TextButton(onPressed: vm.onSave, child: const Text('Save')),
    ),
  );
}

class _SaveFactory extends VmFactory<AppState, SaveConnector, _SaveVm> {
  @override
  _SaveVm fromStore() => _SaveVm(onSave: () => dispatch(SaveNameAction('')));
}

class _SaveVm extends Vm {
  _SaveVm({required this.onSave});

  final VoidCallback onSave;
}

// ---- Mixins -------------------------------------------------------------

class SearchAction extends ReduxAction<AppState> with Debounce {
  SearchAction(this.term);
  final String term;

  @override
  int get debounce => 300; // Milliseconds.

  @override
  Future<AppState> reduce() async =>
      state.copy(description: await searchApi(term));
}

// ---- Persistence --------------------------------------------------------

class AppPersistor extends Persistor<AppState> {
  @override
  Future<AppState?> readState() async => null; // Read from disk, a database, etc.

  @override
  Future<void> persistDifference({
    required AppState? lastPersistedState,
    required AppState newState,
  }) async {
    saved.add(newState);
  }

  @override
  Future<void> deleteState() async {}

  final saved = <AppState>[];
}

// ---- Stand-ins for the user's own code ----------------------------------

Future<String> Function() fetch = () async => '';

Future<String> fetchDescription(int n) => fetch();

final searches = <String>[];

Future<String> searchApi(String term) async {
  searches.add(term);
  return 'Results for $term';
}

void main() {
  setUp(() => fetch = () async => '');

  testWidgets('Quick start: counter, loading and description.', (tester) async {
    final store = Store<AppState>(initialState: const AppState());
    await tester.pumpWidget(
      StoreProvider<AppState>(
        store: store,
        child: const MaterialApp(home: CounterConnector()),
      ),
    );
    expect(find.text('0'), findsOneWidget);

    // The description is pending: the widget shows a spinner. The test
    // decides when the call returns, so no real timer is involved.
    final description = Completer<String>();
    fetch = () => description.future;
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    description.complete('One is a number');
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('One is a number'), findsOneWidget);
  });

  testWidgets('Quick start: a failed load shows the error.', (tester) async {
    final store = Store<AppState>(initialState: const AppState());
    await tester.pumpWidget(
      StoreProvider<AppState>(
        store: store,
        child: const MaterialApp(home: CounterConnector()),
      ),
    );

    fetch = () async => throw const UserException('Offline').noDialog;
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump();

    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('Errors: UserExceptionDialog shows the message.', (tester) async {
    final store = Store<AppState>(initialState: const AppState());
    await tester.pumpWidget(
      StoreProvider<AppState>(
        store: store,
        child: MaterialApp(
          home: UserExceptionDialog<AppState>(child: const SaveConnector()),
        ),
      ),
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Name is required'), findsOneWidget);
    expect(store.state.description, '');
  });

  test('Mixins: SearchAction is debounced.', () async {
    searches.clear();
    final store = Store<AppState>(initialState: const AppState());
    store.dispatch(SearchAction('f'));
    store.dispatch(SearchAction('fl'));
    store.dispatch(SearchAction('flu'));

    await Future<void>.delayed(const Duration(milliseconds: 400));

    expect(searches, ['flu']);
    expect(store.state.description, 'Results for flu');
  });

  test('Mixins: internetChecker can be replaced.', () async {
    final store = Store<AppState>(initialState: const AppState());
    store.internetChecker = () async => false;
    expect(await store.internetChecker(), isFalse);
  });

  test('Testing: IncrementAction', () async {
    final store = Store<AppState>(initialState: const AppState());

    await store.dispatchAndWait(IncrementAction());

    expect(store.state.counter, 1);
  });

  test('Testing: SaveNameAction requires a name', () async {
    final store = Store<AppState>(initialState: const AppState());

    final status = await store.dispatchAndWait(SaveNameAction(''));

    expect(status.isCompletedFailed, isTrue);
    expect(status.originalError, isA<UserException>());
  });

  test('Testing: the counter loads a description', () async {
    fetch = () async => 'Zero';
    final store = Store<AppState>(initialState: const AppState());

    store.dispatch(LoadDescriptionAction());
    await store.waitActions(types: [LoadDescriptionAction]);

    expect(store.state.description, 'Zero');
  });

  test('Persistence: the store saves through the persistor.', () async {
    final persistor = AppPersistor();
    final store = Store<AppState>(
      initialState: await persistor.readState() ?? const AppState(),
      persistor: persistor,
    );

    await store.dispatchAndWait(IncrementAction());
    store.persistAndPausePersistor();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(persistor.saved.last.counter, 1);
  });

  test('Persistence: LocalJsonPersist saves and loads.', () async {
    final dir = Directory.systemTemp.createTempSync('lean_redux_readme_');
    addTearDown(() {
      LocalPersist.setBaseDirectory(null);
      dir.deleteSync(recursive: true);
    });
    LocalPersist.setBaseDirectory(dir);

    final file = LocalJsonPersist('settings');
    await file.save({'theme': 'dark'});
    final settings = await file.load(); // {theme: dark}

    expect(settings, {'theme': 'dark'});
  });
}
