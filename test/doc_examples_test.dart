// Runs the examples of the dartdoc comments in lib/testing.dart,
// lib/src/store_testing.dart, OptimisticUpdate and UpdateStateAction.
// If you change one of those examples, change it here too.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

@immutable
class AppState {
  const AppState({
    this.name = '',
    this.counter = 0,
    this.user,
    this.todoList = const TodoList([]),
    this.prices = const {},
  });

  final String name;
  final int counter;
  final String? user;
  final TodoList todoList;
  final Map<String, int> prices;

  static AppState initial() => const AppState();

  AppState copy({
    String? name,
    int? counter,
    String? user,
    TodoList? todoList,
    Map<String, int>? prices,
  }) => AppState(
    name: name ?? this.name,
    counter: counter ?? this.counter,
    user: user ?? this.user,
    todoList: todoList ?? this.todoList,
    prices: prices ?? this.prices,
  );
}

@immutable
class TodoList {
  const TodoList(this.items);
  final List<String> items;

  TodoList add(String todo) => TodoList([...items, todo]);
}

class ChangeNameAction extends ReduxAction<AppState> {
  ChangeNameAction(this.name);
  final String name;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(name: name);
  }
}

class LoadUserAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    return state.copy(user: 'Mary');
  }
}

class BuyAction extends ReduxAction<AppState> {
  BuyAction(this.stock);
  final String stock;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(prices: {...state.prices, stock: 1});
  }
}

class SellAction extends ReduxAction<AppState> {
  SellAction(this.stock);
  final String stock;

  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(prices: {...state.prices}..remove(stock));
  }
}

class LoadPricesAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(prices: {...state.prices, 'IBM': 100});
  }
}

class StartAppAction extends ReduxAction<AppState> {
  @override
  AppState? reduce() {
    dispatch(LoadUserAction());
    dispatch(LoadPricesAction());
    return null;
  }
}

class LoadAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async {
    await microtask;
    return state.copy(counter: 1);
  }
}

class MyConnector extends StatelessWidget {
  const MyConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, int>(
    converter: (store) => store.state.counter,
    onInit: (store) => store.dispatch(LoadAction()),
    builder: (context, counter) => Text('$counter'),
  );
}

class FakeApi {
  bool fail = false;
  TodoList saved = const TodoList([]);
  final saveStarted = Completer<void>();
  final finishSave = Completer<void>();

  Future<void> saveTodo(String todo) async {
    saveStarted.complete();
    await finishSave.future;
    if (fail) throw Exception('offline');
    saved = saved.add(todo);
  }

  Future<TodoList> loadTodoList() async => saved;
}

late FakeApi api;

class SaveTodoAction extends ReduxAction<AppState>
    with OptimisticUpdate<AppState> {
  SaveTodoAction(this.newTodo);
  final String newTodo;

  @override
  Object? newValue() => state.todoList.add(newTodo);

  @override
  Object? getValueFromState(AppState state) => state.todoList;

  @override
  AppState applyState(Object? value, AppState state) =>
      state.copy(todoList: value as TodoList);

  @override
  Future<void> saveValue(Object? newValue) => api.saveTodo(newTodo);

  @override
  Future<Object?> reloadValue() => api.loadTodoList();
}

void main() {
  test('testing.dart: wait for an action type', () async {
    final store = Store<AppState>(initialState: AppState.initial());
    store.dispatch(LoadUserAction());
    await store.waitActions(types: [LoadUserAction]);
    expect(store.state.user, isNotNull);
  });

  test('StoreTesting.waitCondition', () async {
    final store = Store<AppState>(initialState: AppState.initial());
    store.dispatch(ChangeNameAction('Bill'));
    var action = await store.waitCondition((state) => state.name == 'Bill');
    expect(action, isA<ChangeNameAction>());
  });

  test('StoreTesting.waitActions', () async {
    final store = Store<AppState>(initialState: AppState.initial());

    var buy = BuyAction('IBM');
    var sell = SellAction('TSLA');
    store.dispatch(buy);
    store.dispatch(sell);
    await store.waitActions(actions: [buy, sell]);

    store.dispatch(LoadPricesAction());
    await store.waitActions(types: [LoadPricesAction]);

    store.dispatch(StartAppAction());
    await store.waitActions();

    expect(store.state.user, 'Mary');
    expect(store.state.prices, {'IBM': 100});
  });

  test('StoreTesting.getConnectorTester', () async {
    final store = Store<AppState>(initialState: AppState.initial());
    var connectorTester = store.getConnectorTester(const MyConnector());
    connectorTester.runOnInit();
    await store.waitActions(types: [LoadAction]);
    expect(store.state.counter, 1);
  });

  test('UpdateStateAction', () {
    final store = Store<AppState>(initialState: AppState.initial());
    store.dispatch(UpdateStateAction(const AppState(counter: 5)));
    expect(store.state.counter, 5);
    store.dispatch(
      UpdateStateAction.withReducer((state) => state.copy(counter: 6)),
    );
    expect(store.state.counter, 6);
  });

  group('OptimisticUpdate', () {
    test('shows the new value before the save ends, then the reloaded '
        'one', () async {
      api = FakeApi();
      final store = Store<AppState>(initialState: AppState.initial());
      final done = store.dispatchAndWait(SaveTodoAction('milk'));

      await api.saveStarted.future;
      expect(store.state.todoList.items, ['milk']);

      api.finishSave.complete();
      await done;
      expect(store.state.todoList.items, ['milk']);
      expect(store.state.todoList, same(api.saved));
    });

    test('rolls back when the save fails', () async {
      api = FakeApi()..fail = true;
      final store = Store<AppState>(initialState: AppState.initial());
      final done = store.dispatchAndWait(SaveTodoAction('milk'));

      await api.saveStarted.future;
      expect(store.state.todoList.items, ['milk']);

      api.finishSave.complete();
      await done;
      expect(store.state.todoList.items, isEmpty);
    });
  });
}
