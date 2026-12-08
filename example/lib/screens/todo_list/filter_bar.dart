import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import '../../actions/view_actions.dart';
import '../../state/app_state.dart';

/// Connects [FilterBarWidget] to the store.
class FilterBarConnector extends StatelessWidget {
  const FilterBarConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => FilterBarWidget(
      filter: vm.filter,
      activeCount: vm.activeCount,
      doneCount: vm.doneCount,
      onFilter: vm.onFilter,
      onSearch: vm.onSearch,
    ),
  );
}

class _Factory extends VmFactory<AppState, FilterBarConnector, _Vm> {
  @override
  _Vm fromStore() {
    final doneCount = state.todos.where((todo) => todo.done).length;
    return _Vm(
      filter: state.filter,
      activeCount: state.todos.length - doneCount,
      doneCount: doneCount,
      onFilter: (filter) => dispatch(SetFilterAction(filter)),
      onSearch: (text) => dispatch(SearchAction(text)),
    );
  }
}

class _Vm extends Vm {
  _Vm({
    required this.filter,
    required this.activeCount,
    required this.doneCount,
    required this.onFilter,
    required this.onSearch,
  }) : super(equals: [filter, activeCount, doneCount]);

  final Filter filter;
  final int activeCount;
  final int doneCount;
  final ValueChanged<Filter> onFilter;
  final ValueChanged<String> onSearch;
}

/// A search field and the all / active / done switch.
class FilterBarWidget extends StatelessWidget {
  const FilterBarWidget({
    super.key,
    required this.filter,
    required this.activeCount,
    required this.doneCount,
    required this.onFilter,
    required this.onSearch,
  });

  final Filter filter;
  final int activeCount;
  final int doneCount;
  final ValueChanged<Filter> onFilter;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Column(
      children: [
        TextField(
          key: const Key('search'),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search',
            isDense: true,
          ),
          onChanged: onSearch,
        ),
        const SizedBox(height: 12),
        SegmentedButton<Filter>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: Filter.all,
              label: Text('All ${activeCount + doneCount}'),
            ),
            ButtonSegment(
              value: Filter.active,
              label: Text('Active $activeCount'),
            ),
            ButtonSegment(value: Filter.done, label: Text('Done $doneCount')),
          ],
          selected: {filter},
          onSelectionChanged: (selection) => onFilter(selection.single),
        ),
      ],
    ),
  );
}
