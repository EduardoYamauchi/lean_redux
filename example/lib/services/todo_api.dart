import '../state/todo.dart';

/// A request to the server failed.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => 'ApiException: $message';
}

/// A fake task server. It keeps the tasks in memory and answers after
/// [latency], so the app shows its loading states.
///
/// A real app would make HTTP calls here. The actions only see this class
/// through the store's environment, so tests can pass their own.
class TodoApi {
  TodoApi({
    List<Todo> initial = const [],
    this.latency = const Duration(milliseconds: 400),
  }) : _todos = [...initial],
       _nextId = initial.fold(0, (max, t) => t.id > max ? t.id : max) + 1;

  final Duration latency;
  final List<Todo> _todos;
  int _nextId;

  /// When true, every request fails with an [ApiException].
  bool failing = false;

  Future<List<Todo>> load() async {
    await _respond();
    return List.of(_todos);
  }

  Future<Todo> add(String title) async {
    await _respond();
    final todo = Todo(id: _nextId++, title: title);
    _todos.add(todo);
    return todo;
  }

  Future<void> update(Todo todo) async {
    await _respond();
    final index = _todos.indexWhere((t) => t.id == todo.id);
    if (index == -1) throw const ApiException('This task no longer exists.');
    _todos[index] = todo;
  }

  Future<void> delete(int id) async {
    await _respond();
    _todos.removeWhere((t) => t.id == id);
  }

  Future<void> _respond() async {
    await Future<void>.delayed(latency);
    if (failing) throw const ApiException('The server is not answering.');
  }
}

/// What the actions reach through the store's environment.
class Services {
  const Services({required this.api});

  final TodoApi api;
}
