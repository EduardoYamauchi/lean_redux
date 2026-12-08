import 'package:flutter/foundation.dart';
import 'package:lean_redux/lean_redux.dart';

import 'todo.dart';

/// Which tasks the list shows.
enum Filter { all, active, done }

/// The whole state of the app, in one immutable object.
///
/// Only actions change it, by returning a new [AppState] from `reduce`.
@immutable
class AppState {
  AppState({
    this.todos = const [],
    this.filter = Filter.all,
    this.search = '',
    this.demo = const DemoSettings(),
    Event<bool>? clearNewTodo,
  }) : clearNewTodo = clearNewTodo ?? Event<bool>.spent();

  /// Never change this list: actions build a new one. Keeping it untouched also
  /// lets a view model tell, with `==`, whether it changed.
  final List<Todo> todos;
  final Filter filter;

  /// The text typed in the search field, after the debounce.
  final String search;

  /// Switches that make the fake server fail, to try the error paths.
  final DemoSettings demo;

  /// Tells the "new task" text field to clear itself. A text field keeps its
  /// text in a controller, outside the state, so an [Event] reaches it once.
  final Event<bool> clearNewTodo;

  Todo? todoById(int id) {
    for (final todo in todos) {
      if (todo.id == id) return todo;
    }
    return null;
  }

  AppState copy({
    List<Todo>? todos,
    Filter? filter,
    String? search,
    DemoSettings? demo,
    Event<bool>? clearNewTodo,
  }) => AppState(
    todos: todos ?? this.todos,
    filter: filter ?? this.filter,
    search: search ?? this.search,
    demo: demo ?? this.demo,
    clearNewTodo: clearNewTodo ?? this.clearNewTodo,
  );

  /// What the app saves to disk. Search and demo switches start fresh.
  Map<String, Object?> toJson() => {
    'todos': [for (final todo in todos) todo.toJson()],
    'filter': filter.name,
  };

  static AppState fromJson(Map<String, Object?> json) => AppState(
    todos: [
      for (final item in json['todos']! as List<Object?>)
        Todo.fromJson((item! as Map).cast<String, Object?>()),
    ],
    filter: Filter.values.byName(json['filter']! as String),
  );

  @override
  String toString() =>
      'AppState(${todos.length} todos, filter: ${filter.name}, '
      'search: "$search", $demo)';
}

/// Switches for trying the error paths of the app.
@immutable
class DemoSettings {
  const DemoSettings({this.offline = false, this.serverFails = false});

  /// Pretends the device has no internet.
  final bool offline;

  /// Makes every request to the fake server fail.
  final bool serverFails;

  DemoSettings copy({bool? offline, bool? serverFails}) => DemoSettings(
    offline: offline ?? this.offline,
    serverFails: serverFails ?? this.serverFails,
  );

  @override
  bool operator ==(Object other) =>
      other is DemoSettings &&
      other.offline == offline &&
      other.serverFails == serverFails;

  @override
  int get hashCode => Object.hash(offline, serverFails);

  @override
  String toString() =>
      'DemoSettings(offline: $offline, serverFails: $serverFails)';
}
