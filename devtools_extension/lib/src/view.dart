import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/material.dart';

import 'controller.dart';
import 'model.dart';

/// The whole extension screen.
class LeanReduxView extends StatelessWidget {
  const LeanReduxView({super.key, required this.controller});

  final LeanReduxController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final waiting = !controller.enabled && controller.records.isEmpty;
      return Padding(
        padding: const EdgeInsets.all(denseSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Toolbar(controller: controller),
            if (controller.problem != null)
              _Banner(message: controller.problem!),
            const SizedBox(height: denseSpacing),
            Expanded(
              child: waiting
                  ? const _Centered(
                      'Waiting for the app to create a lean_redux Store.',
                    )
                  : SplitPane(
                      axis: Axis.horizontal,
                      initialFractions: const [0.4, 0.6],
                      children: [
                        _ActionList(controller: controller),
                        _Details(controller: controller),
                      ],
                    ),
            ),
          ],
        ),
      );
    },
  );
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller});

  final LeanReduxController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stores = controller.stores;
    return Row(
      children: [
        if (stores.length > 1) ...[
          DropdownButton<int>(
            key: const Key('store-picker'),
            value: controller.storeId,
            onChanged: (id) => id == null ? null : controller.selectStore(id),
            items: [
              for (final MapEntry(key: id, value: type) in stores.entries)
                DropdownMenuItem(value: id, child: Text('Store $id ($type)')),
            ],
          ),
          const SizedBox(width: defaultSpacing),
        ],
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: TextField(
              key: const Key('filter'),
              onChanged: controller.setFilter,
              style: theme.regularTextStyle,
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: defaultIconSize),
                hintText: 'Filter actions',
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ),
        const SizedBox(width: defaultSpacing),
        Expanded(
          child: Text(
            '${controller.dispatchCount} dispatched · '
            '${controller.runningCount} running · '
            '${controller.failedCount} failed',
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: theme.subtleTextStyle,
          ),
        ),
        const SizedBox(width: defaultSpacing),
        DevToolsButton(
          key: const Key('current-state'),
          icon: Icons.account_tree_outlined,
          label: 'Current state',
          minScreenWidthForText: 900,
          onPressed: () {
            controller.select(null);
            unawaited(controller.refreshState());
          },
        ),
        const SizedBox(width: denseSpacing),
        DevToolsButton(
          key: const Key('clear'),
          icon: Icons.block,
          label: 'Clear',
          minScreenWidthForText: 900,
          onPressed: controller.clear,
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: denseSpacing),
      padding: const EdgeInsets.all(denseSpacing),
      color: colors.errorContainer,
      child: Text(message, style: TextStyle(color: colors.onErrorContainer)),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered(this.message);

  final String message;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(message, style: Theme.of(context).subtleTextStyle));
}

class _ActionList extends StatelessWidget {
  const _ActionList({required this.controller});

  final LeanReduxController controller;

  @override
  Widget build(BuildContext context) {
    final records = controller.visibleRecords;
    return DevToolsAreaPane(
      header: AreaPaneHeader(
        title: Text('Actions (${records.length})'),
        roundedTopBorder: false,
        includeTopBorder: false,
      ),
      child: records.isEmpty
          ? const _Centered('Dispatch an action in the app to see it here.')
          : ListView.builder(
              itemCount: records.length,
              itemBuilder: (context, index) => _ActionRow(
                key: Key('action-$index'),
                record: records[index],
                selected: identical(records[index], controller.selected),
                onTap: () => controller.select(records[index]),
              ),
            ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.record,
    required this.selected,
    required this.onTap,
  });

  final ActionRecord record;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.selectedRowBackgroundColor
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: denseSpacing,
            vertical: densePadding,
          ),
          child: Row(
            children: [
              _StatusIcon(record: record),
              const SizedBox(width: denseSpacing),
              Expanded(
                child: Text(
                  record.action,
                  overflow: TextOverflow.ellipsis,
                  style: theme.regularTextStyle,
                ),
              ),
              Text(
                formatDuration(record.duration),
                style: theme.subtleTextStyle,
              ),
              const SizedBox(width: defaultSpacing),
              Text(formatTime(record.started), style: theme.subtleTextStyle),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.record});

  final ActionRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: defaultIconSize,
      child: switch (record.status) {
        ActionStatus.running => const CircularProgressIndicator(strokeWidth: 2),
        ActionStatus.failed => Icon(
          Icons.error_outline,
          size: defaultIconSize,
          color: colors.error,
          semanticLabel: 'Failed',
        ),
        ActionStatus.done => Icon(
          record.swallowed ? Icons.warning_amber : Icons.check_circle_outline,
          size: defaultIconSize,
          color: record.swallowed ? colors.warningContainer : colors.primary,
          semanticLabel: record.swallowed ? 'Error swallowed' : 'Done',
        ),
      },
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.controller});

  final LeanReduxController controller;

  @override
  Widget build(BuildContext context) {
    final record = controller.selected;
    if (record == null) {
      final state = controller.currentState;
      return DevToolsAreaPane(
        header: const AreaPaneHeader(
          title: Text('Current state'),
          roundedTopBorder: false,
          includeTopBorder: false,
        ),
        child: state == null
            ? const _Centered('No state yet.')
            : StateTreeView(
                key: const ValueKey('current'),
                root: state,
                changed: const {},
              ),
      );
    }

    final theme = Theme.of(context);
    final state = record.state;
    final before = record.stateBefore;
    final changed = (state != null && before != null && record.stateChanged)
        ? changedPaths(before, state)
        : const <String>{};
    return DevToolsAreaPane(
      header: AreaPaneHeader(
        title: Text(record.action),
        roundedTopBorder: false,
        includeTopBorder: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(defaultSpacing),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(record.text, style: theme.regularTextStyle),
                const SizedBox(height: densePadding),
                Text(_summary(record), style: theme.subtleTextStyle),
                if (record.error != null) ...[
                  const SizedBox(height: denseSpacing),
                  SelectableText(
                    record.error!,
                    key: const Key('error'),
                    style: theme.regularTextStyle.copyWith(
                      color: record.swallowed
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(denseSpacing),
            child: Text(
              key: const Key('state-note'),
              _stateNote(record),
              style: theme.subtleTextStyle,
            ),
          ),
          Expanded(
            child: state == null
                ? const SizedBox()
                : StateTreeView(
                    key: ObjectKey(record),
                    root: state,
                    changed: changed,
                  ),
          ),
        ],
      ),
    );
  }

  static String _stateNote(ActionRecord record) {
    if (record.status == ActionStatus.running) {
      return 'Running. The state shows when it ends.';
    }
    if (record.state == null) {
      return record.kept && record.version != null
          ? 'Reading the state…'
          : 'The app no longer has this state. It keeps the last 200, and '
                'forgets them when it restarts.';
    }
    if (!record.stateChanged) return 'This action kept the state.';
    return record.stateBefore == null
        ? 'State after this action.'
        : 'State after this action. Changes are highlighted.';
  }

  static String _summary(ActionRecord record) {
    final duration = formatDuration(record.duration);
    final took = duration.isEmpty ? '' : ' in $duration';
    return switch (record.status) {
      ActionStatus.running => 'Running since ${formatTime(record.started)}',
      ActionStatus.failed =>
        record.userException
            ? 'Failed$took with a UserException'
            : 'Failed$took',
      ActionStatus.done =>
        record.swallowed
            ? 'Finished$took. wrapError swallowed its error'
            : 'Finished$took',
    };
  }
}

/// A state tree, with the nodes in [changed] highlighted and open.
class StateTreeView extends StatefulWidget {
  const StateTreeView({super.key, required this.root, required this.changed});

  final StateNode root;
  final Set<String> changed;

  @override
  State<StateTreeView> createState() => _StateTreeViewState();
}

class _StateTreeViewState extends State<StateTreeView> {
  late final Set<String> _open = {'', ...widget.changed};

  @override
  Widget build(BuildContext context) {
    final rows = <(String, StateNode, int)>[];
    void add(StateNode node, String path, int depth) {
      rows.add((path, node, depth));
      if (!_open.contains(path)) return;
      for (var i = 0; i < node.children.length; i++) {
        final child = node.children[i];
        add(child, StateNode.childPath(path, child, i), depth + 1);
      }
    }

    add(widget.root, '', 0);
    final theme = Theme.of(context);
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final (path, node, depth) = rows[index];
        final open = _open.contains(path);
        final hasChildren = node.children.isNotEmpty;
        final changed = widget.changed.contains(path);
        return Material(
          color: changed
              ? theme.colorScheme.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          child: InkWell(
            key: Key('node$path'),
            onTap: hasChildren
                ? () => setState(
                    () => open ? _open.remove(path) : _open.add(path),
                  )
                : null,
            child: Padding(
              padding: EdgeInsets.only(
                left: denseSpacing + depth * defaultSpacing * 1.5,
                right: denseSpacing,
                top: densePadding / 2,
                bottom: densePadding / 2,
              ),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: defaultIconSize,
                    child: hasChildren
                        ? Icon(
                            open ? Icons.expand_more : Icons.chevron_right,
                            size: defaultIconSize,
                          )
                        : null,
                  ),
                  const SizedBox(width: densePadding),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (node.name != null)
                            TextSpan(
                              text: '${node.name}: ',
                              style: theme.regularTextStyle.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          TextSpan(
                            text: node.value,
                            style: theme.fixedFontStyle,
                          ),
                          TextSpan(
                            text: node.value.isEmpty
                                ? node.type
                                : '  ${node.type}',
                            style: theme.subtleTextStyle,
                          ),
                        ],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
