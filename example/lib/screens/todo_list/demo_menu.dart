import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import '../../actions/view_actions.dart';
import '../../state/app_state.dart';

/// Connects [DemoMenuWidget] to the store.
class DemoMenuConnector extends StatelessWidget {
  const DemoMenuConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => DemoMenuWidget(
      offline: vm.offline,
      serverFails: vm.serverFails,
      onOffline: vm.onOffline,
      onServerFails: vm.onServerFails,
    ),
  );
}

class _Factory extends VmFactory<AppState, DemoMenuConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    offline: state.demo.offline,
    serverFails: state.demo.serverFails,
    onOffline: (value) => dispatch(SetOfflineAction(value)),
    onServerFails: (value) => dispatch(SetServerFailsAction(value)),
  );
}

class _Vm extends Vm {
  _Vm({
    required this.offline,
    required this.serverFails,
    required this.onOffline,
    required this.onServerFails,
  }) : super(equals: [offline, serverFails]);

  final bool offline;
  final bool serverFails;
  final ValueChanged<bool> onOffline;
  final ValueChanged<bool> onServerFails;
}

/// A menu with two switches that break things on purpose, to try the error
/// paths: no internet, and a server that fails.
class DemoMenuWidget extends StatelessWidget {
  const DemoMenuWidget({
    super.key,
    required this.offline,
    required this.serverFails,
    required this.onOffline,
    required this.onServerFails,
  });

  final bool offline;
  final bool serverFails;
  final ValueChanged<bool> onOffline;
  final ValueChanged<bool> onServerFails;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Break things',
    icon: Icon(offline || serverFails ? Icons.science : Icons.science_outlined),
    onSelected: (item) => switch (item) {
      'offline' => onOffline(!offline),
      _ => onServerFails(!serverFails),
    },
    itemBuilder: (context) => [
      CheckedPopupMenuItem(
        value: 'offline',
        checked: offline,
        child: const Text('No internet'),
      ),
      CheckedPopupMenuItem(
        value: 'server',
        checked: serverFails,
        child: const Text('Server fails'),
      ),
    ],
  );
}
