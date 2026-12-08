import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import '../../actions/todo_actions.dart';
import '../../state/app_state.dart';

/// Connects [NewTodoWidget] to the store.
class NewTodoConnector extends StatelessWidget {
  const NewTodoConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => NewTodoWidget(
      isSaving: vm.isSaving,
      clearText: vm.clearText,
      onAdd: vm.onAdd,
    ),
  );
}

class _Factory extends VmFactory<AppState, NewTodoConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    isSaving: isWaiting(AddTodoAction),
    clearText: state.clearNewTodo,
    onAdd: (title) => dispatch(AddTodoAction(title)),
  );
}

class _Vm extends Vm {
  _Vm({required this.isSaving, required this.clearText, required this.onAdd})
    : super(equals: [isSaving, clearText]);

  final bool isSaving;
  final Event<bool> clearText;
  final ValueChanged<String> onAdd;
}

/// A text field and an "Add" button. It knows nothing about the store.
class NewTodoWidget extends StatefulWidget {
  const NewTodoWidget({
    super.key,
    required this.isSaving,
    required this.clearText,
    required this.onAdd,
  });

  final bool isSaving;

  /// Clears the text field once, after a task is added.
  final Event<bool> clearText;

  final ValueChanged<String> onAdd;

  @override
  State<NewTodoWidget> createState() => _NewTodoWidgetState();
}

class _NewTodoWidgetState extends State<NewTodoWidget> {
  final _controller = TextEditingController();

  @override
  void didUpdateWidget(NewTodoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.clearText.consume() ?? false) _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() => widget.onAdd(_controller.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('new-todo'),
            controller: _controller,
            decoration: const InputDecoration(
              hintText: 'What needs doing?',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: (_) => _add(),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: widget.isSaving ? null : _add,
          child: widget.isSaving
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Add'),
        ),
      ],
    ),
  );
}
