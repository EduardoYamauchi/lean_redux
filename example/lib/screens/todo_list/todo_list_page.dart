import 'package:flutter/material.dart';

import 'demo_menu.dart';
import 'filter_bar.dart';
import 'new_todo.dart';
import 'todo_list.dart';

/// The home screen. It only lays out the connectors: each one reads its own
/// part of the state, so a change rebuilds only the part that shows it.
class TodoListPage extends StatelessWidget {
  const TodoListPage({super.key});

  static const route = '/';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tasks'),
      actions: const [RefreshButtonConnector(), DemoMenuConnector()],
    ),
    body: const Column(
      children: [
        NewTodoConnector(),
        FilterBarConnector(),
        Expanded(child: TodoListConnector()),
      ],
    ),
  );
}
