import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

import 'src/controller.dart';
import 'src/view.dart';
import 'src/vm_connection.dart';

void main() => runApp(const LeanReduxDevToolsExtension());

/// The lean_redux tab in DevTools.
class LeanReduxDevToolsExtension extends StatelessWidget {
  const LeanReduxDevToolsExtension({super.key});

  @override
  Widget build(BuildContext context) =>
      const DevToolsExtension(child: _Screen());
}

class _Screen extends StatefulWidget {
  const _Screen();

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  // Created after DevToolsExtension, which sets up serviceManager.
  late final controller = LeanReduxController(VmConnection());

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LeanReduxView(controller: controller);
}
