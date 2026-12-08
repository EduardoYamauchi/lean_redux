import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import '../../actions/todo_actions.dart';
import '../../state/app_state.dart';

/// The screen for one task. The list opens it with
/// `NavigateAction.pushNamed(TodoDetailPage.route, arguments: id)`.
class TodoDetailPage extends StatelessWidget {
  const TodoDetailPage({super.key, required this.id});

  static const route = '/todo';

  final int id;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Task')),
    body: TodoDetailConnector(id: id),
  );
}

/// Connects [TodoDetailWidget] to the store, for the task with [id].
class TodoDetailConnector extends StatelessWidget {
  const TodoDetailConnector({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    // The factory gets the connector, to read [id].
    vm: () => _Factory(this),
    builder: (context, vm) => TodoDetailWidget(
      title: vm.title,
      done: vm.done,
      isBusy: vm.isBusy,
      onRename: vm.onRename,
      onToggle: vm.onToggle,
      onDelete: vm.onDelete,
    ),
  );
}

class _Factory extends VmFactory<AppState, TodoDetailConnector, _Vm> {
  _Factory(super.connector);

  @override
  _Vm fromStore() {
    final id = connector.id;
    final todo = state.todoById(id);
    return _Vm(
      title: todo?.title,
      done: todo?.done ?? false,
      isBusy: isWaiting([RenameTodoAction, DeleteTodoAction]),
      onRename: (title) => dispatch(RenameTodoAction(id, title)),
      onToggle: () => dispatch(ToggleTodoAction(id)),
      // dispatchAndWait tells when the action ends and whether it worked.
      // The screen closes only if the task was really deleted.
      onDelete: () async {
        final status = await dispatchAndWait(DeleteTodoAction(id));
        if (status.isCompletedOk) dispatch(NavigateAction.pop());
      },
    );
  }
}

class _Vm extends Vm {
  _Vm({
    required this.title,
    required this.done,
    required this.isBusy,
    required this.onRename,
    required this.onToggle,
    required this.onDelete,
  }) : super(equals: [title, done, isBusy]);

  /// Null when the task no longer exists.
  final String? title;
  final bool done;
  final bool isBusy;
  final ValueChanged<String> onRename;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
}

/// Shows one task: its name, a done switch and a delete button.
class TodoDetailWidget extends StatelessWidget {
  const TodoDetailWidget({
    super.key,
    required this.title,
    required this.done,
    required this.isBusy,
    required this.onRename,
    required this.onToggle,
    required this.onDelete,
  });

  final String? title;
  final bool done;
  final bool isBusy;
  final ValueChanged<String> onRename;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    if (title == null) {
      return const Center(child: Text('This task no longer exists.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextFormField(
          // A new key when the name changes resets the field to it.
          key: ValueKey(title),
          initialValue: title,
          enabled: !isBusy,
          decoration: const InputDecoration(
            labelText: 'Name',
            helperText: 'Press enter to save',
            border: OutlineInputBorder(),
          ),
          onFieldSubmitted: onRename,
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Done'),
          value: done,
          onChanged: (_) => onToggle(),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: isBusy ? null : onDelete,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
        ),
        if (isBusy) ...[
          const SizedBox(height: 24),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }
}
