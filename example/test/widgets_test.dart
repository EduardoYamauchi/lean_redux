import 'package:example/actions/todo_actions.dart';
import 'package:example/actions/view_actions.dart';
import 'package:example/app.dart';
import 'package:example/screens/todo_list/todo_list.dart';
import 'package:example/services/todo_api.dart';
import 'package:example/state/app_state.dart';
import 'package:example/state/todo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

const _milk = Todo(id: 1, title: 'Buy milk');
const _bread = Todo(id: 2, title: 'Buy bread', done: true);

void main() {
  setUpAll(() => NavigateAction.setNavigatorKey(navigatorKey));

  // A dumb widget takes plain values and callbacks, so it needs no store.
  testWidgets('TodoListWidget shows the tasks and reports taps', (
    tester,
  ) async {
    final toggled = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodoListWidget(
            todos: const [_milk, _bread],
            isLoading: false,
            error: 'Could not load your tasks.',
            emptyText: '',
            onToggle: toggled.add,
            onOpen: (_) {},
            onRefresh: () async {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buy milk'));

    expect(toggled, [1]);
    expect(find.text('Buy bread'), findsOneWidget);
    expect(find.text('Could not load your tasks.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  group('The app', () {
    late TodoApi api;
    late Store<AppState> store;

    Future<void> pumpApp(WidgetTester tester) async {
      api = TodoApi(initial: [_milk, _bread], latency: Duration.zero);
      store = createStore(
        initialState: AppState(todos: const [_milk, _bread]),
        api: api,
        // Widget tests run on fake time, where the device check never ends.
        internetChecker: () async => true,
      );
      await tester.pumpWidget(TodoApp(store: store));
    }

    testWidgets('adds a task and clears the field', (tester) async {
      await pumpApp(tester);

      await tester.enterText(find.byKey(const Key('new-todo')), 'Call mom');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('Call mom'), findsOneWidget);
      expect(find.text('All 3'), findsOneWidget);
      final field = tester.widget<TextField>(find.byKey(const Key('new-todo')));
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('an empty task opens the error dialog', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('Type a task first.'), findsOneWidget);
    });

    testWidgets('filters and searches', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.text('Active 1'));
      await tester.pumpAndSettle();
      expect(find.text('Buy bread'), findsNothing);

      await tester.tap(find.text('All 2'));
      await tester.enterText(find.byKey(const Key('search')), 'bread');
      await tester.pump(const Duration(milliseconds: 300)); // The debounce.
      await tester.pumpAndSettle();
      expect(find.text('Buy milk'), findsNothing);
      expect(find.text('Buy bread'), findsOneWidget);
    });

    testWidgets('opens a task, renames it and deletes it', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Open').first);
      await tester.pumpAndSettle();
      expect(find.text('Task'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Buy oat milk');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(store.state.todoById(1)!.title, 'Buy oat milk');

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Tasks'), findsOneWidget); // Back on the list.
      expect(find.text('Buy oat milk'), findsNothing);
    });

    testWidgets('a failed delete keeps the screen open and explains why', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Open').first);
      await tester.pumpAndSettle();

      store.dispatch(SetServerFailsAction(true));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Could not delete "Buy milk".'), findsOneWidget);
      expect(find.text('Task'), findsOneWidget);
    });

    testWidgets('offline, the list says so and offers a retry', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Break things'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'No internet'),
      );
      await tester.pumpAndSettle();
      expect(store.state.demo.offline, isTrue);
      await store.dispatchAndWait(LoadTodosAction());
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    });
  });

  testWidgets('the refresh button spins while loading', (tester) async {
    final store = createStore(
      initialState: AppState(),
      api: TodoApi(
        initial: [_milk],
        latency: const Duration(milliseconds: 100),
      ),
      internetChecker: () async => true,
    );
    await tester.pumpWidget(TodoApp(store: store));

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  // MockStore swaps chosen actions for others. Here LoadTodosAction does
  // nothing, so the screen shows exactly the state the test gives it.
  testWidgets('with MockStore, the screen shows the state as given', (
    tester,
  ) async {
    final store = MockStore<AppState>(
      initialState: AppState(todos: const [_milk], filter: Filter.active),
      environment: Services(api: TodoApi()),
      mocks: {LoadTodosAction: null},
    );
    await tester.pumpWidget(TodoApp(store: store));

    await tester.drag(find.text('Buy milk'), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(find.text('Buy milk'), findsOneWidget);
    expect(find.text('Active 1'), findsOneWidget);
  });
}
