import 'package:example/actions/todo_actions.dart';
import 'package:example/actions/view_actions.dart';
import 'package:example/app.dart';
import 'package:example/services/app_persistor.dart';
import 'package:example/services/json_file.dart';
import 'package:example/services/todo_api.dart';
import 'package:example/state/app_state.dart';
import 'package:example/state/todo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

// Action tests need no widgets: create a store, dispatch, check the state.

const _milk = Todo(id: 1, title: 'Buy milk');
const _bread = Todo(id: 2, title: 'Buy bread', done: true);

late TodoApi api;
late Store<AppState> store;

void main() {
  setUp(() {
    api = TodoApi(initial: [_milk, _bread], latency: Duration.zero);
    // The tests don't depend on the machine's network.
    store = createStore(
      initialState: AppState(),
      api: api,
      internetChecker: () async => true,
    );
  });

  group('LoadTodosAction', () {
    test('loads the tasks from the server', () async {
      await store.dispatchAndWait(LoadTodosAction());

      expect(store.state.todos, [_milk, _bread]);
    });

    test('offline, fails at once and opens no dialog', () async {
      await store.dispatchAndWait(SetOfflineAction(true));

      final status = await store.dispatchAndWait(LoadTodosAction());

      expect(status.isCompletedFailed, isTrue);
      final error = status.wrappedError! as UserException;
      expect(error, isA<ConnectionException>());
      expect(error.ifOpenDialog, isFalse);
      expect(store.state.todos, isEmpty);
    });

    test(
      'retries when the server fails, then shows its own message',
      () async {
        api.failing = true;

        final status = await store.dispatchAndWait(LoadTodosAction());

        final error = status.wrappedError! as UserException;
        expect(error.message, 'Could not load your tasks.');
        expect(error.ifOpenDialog, isFalse);
      },
      // Retry waits 0.35 + 0.7 + 1.4 seconds between its 4 attempts. The
      // timeout leaves room for a slow CI machine.
      timeout: const Timeout(Duration(seconds: 60)),
    );

    test('a second load within the throttle period is skipped', () async {
      expect(LoadTodosAction().throttle, 2000);

      // The throttle runs on the real clock. A 60 second one can't end
      // between the two loads, even on a slow CI machine.
      await store.dispatchAndWait(_LongThrottleLoadAction());
      api.failing = true; // Would fail if it ran.

      final status = await store.dispatchAndWait(_LongThrottleLoadAction());

      expect(status.isDispatchAborted, isTrue);
    });
  });

  group('AddTodoAction', () {
    test('adds the task the server returns, and clears the field', () async {
      await store.dispatchAndWait(AddTodoAction('  Call mom '));

      expect(store.state.todos.single.title, 'Call mom');
      expect(store.state.todos.single.id, 3);
      expect(store.state.clearNewTodo.consume(), isTrue);
    });

    test('an empty title shows an error and adds nothing', () async {
      final status = await store.dispatchAndWait(AddTodoAction('  '));

      expect(status.isCompletedFailed, isTrue);
      expect(
        (status.wrappedError! as UserException).message,
        'Type a task first.',
      );
      expect(await api.load(), [_milk, _bread]);
    });

    test('a second tap while saving is ignored', () async {
      final slow = TodoApi(latency: const Duration(milliseconds: 50));
      store = createStore(initialState: AppState(), api: slow);

      await Future.wait([
        store.dispatchAndWait(AddTodoAction('Once')),
        store.dispatchAndWait(AddTodoAction('Once')),
      ]);

      expect(store.state.todos, hasLength(1));
    });
  });

  group('ToggleTodoAction', () {
    setUp(() => store.dispatchAndWait(LoadTodosAction()));

    test('checks the task before the server answers', () async {
      final saving = store.dispatchAndWait(ToggleTodoAction(1));

      expect(store.state.todoById(1)!.done, isTrue);
      await saving;
      expect((await api.load()).first.done, isTrue);
    });

    test('puts the check mark back when saving fails', () async {
      api.failing = true;

      await store.dispatchAndWait(ToggleTodoAction(1));

      expect(store.state.todoById(1)!.done, isFalse);
    });
  });

  group('DeleteTodoAction', () {
    setUp(() => store.dispatchAndWait(LoadTodosAction()));

    test('deletes the task', () async {
      await store.dispatchAndWait(DeleteTodoAction(1));

      expect(store.state.todos, [_bread]);
    });

    test('names the task when the server fails', () async {
      api.failing = true;

      final status = await store.dispatchAndWait(DeleteTodoAction(1));

      final error = status.wrappedError! as UserException;
      expect(error.message, 'Could not delete "Buy milk".');
      expect(error.reason, 'The server is not answering.');
      expect(store.state.todos, hasLength(2));
    });
  });

  test('RenameTodoAction renames, and refuses an empty name', () async {
    await store.dispatchAndWait(LoadTodosAction());

    await store.dispatchAndWait(RenameTodoAction(1, 'Buy oat milk'));
    final status = await store.dispatchAndWait(RenameTodoAction(1, ''));

    expect(store.state.todoById(1)!.title, 'Buy oat milk');
    expect(status.isCompletedFailed, isTrue);
  });

  test('the global wrapError turns server errors into messages', () async {
    await store.dispatchAndWait(LoadTodosAction());
    api.failing = true;

    final status = await store.dispatchAndWait(RenameTodoAction(1, 'Tea'));

    final error = status.wrappedError! as UserException;
    expect(error.message, 'The server is not answering.');
    expect(error.ifOpenDialog, isTrue);
  });

  test('SearchAction keeps only the last text typed', () async {
    store.dispatch(SearchAction('m'));
    store.dispatch(SearchAction('mi'));
    await store.dispatchAndWait(SearchAction('milk '));

    expect(store.state.search, 'milk');
  });

  test('SetServerFailsAction breaks the fake server', () async {
    await store.dispatchAndWait(SetServerFailsAction(true));

    expect(api.failing, isTrue);
    expect(store.state.demo.serverFails, isTrue);
  });

  test('AppPersistor saves the tasks and the filter, not the search', () async {
    final persistor = AppPersistor(JsonFile('actions_test'));
    final state = AppState(
      todos: const [_milk, _bread],
      filter: Filter.done,
      search: 'milk',
    );

    await persistor.persistDifference(
      lastPersistedState: null,
      newState: state,
    );
    final read = (await persistor.readState())!;
    await persistor.deleteState();

    expect(read.todos, [_milk, _bread]);
    expect(read.filter, Filter.done);
    expect(read.search, '');
    expect(await persistor.readState(), isNull);
  });
}

class _LongThrottleLoadAction extends LoadTodosAction {
  @override
  int get throttle => 60000;
}
