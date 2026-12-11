// Test methods are named test_..., as test_reflective_loader expects.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:lean_redux_lints/lean_redux_lints.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import 'lean_redux_stub.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AvoidStoreInWidgetsTest);
  });
}

@reflectiveTest
class AvoidStoreInWidgetsTest extends AnalysisRuleTest with LeanReduxPackage {
  @override
  void setUp() {
    rule = AvoidStoreInWidgets();
    addLeanReduxPackage();
    super.setUp();
  }

  Future<void> test_statelessWidget_build_readsState() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class Counter extends StatelessWidget {
  const Counter({super.key, required this.store});

  final Store<int> store;

  @override
  Widget build(BuildContext context) => Text('${store.state}');
}
''';
    await assertDiagnostics(code, [
      lint(
        code.indexOf('store.state'),
        'store.state'.length,
        messageContainsAll: ["shouldn't use the store"],
        correctionContains: 'StoreConnector with a VmFactory',
      ),
    ]);
  }

  Future<void> test_statelessWidget_build_storeProviderOf() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class Counter extends StatelessWidget {
  const Counter({super.key});

  @override
  Widget build(BuildContext context) =>
      Text('${StoreProvider.of<int>(context).state}');
}
''';
    await assertDiagnostics(code, [
      lint(
        code.indexOf('StoreProvider.of<int>(context).state'),
        'StoreProvider.of<int>(context).state'.length,
      ),
    ]);
  }

  Future<void> test_state_initState_dispatch() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class LoadAction extends ReduxAction<int> {}

class Page extends StatefulWidget {
  const Page({super.key, required this.store});

  final Store<int> store;

  @override
  State<Page> createState() => _PageState();
}

class _PageState extends State<Page> {
  @override
  void initState() {
    super.initState();
    widget.store.dispatch(LoadAction());
  }

  @override
  Widget build(BuildContext context) => const Text('');
}
''';
    await assertDiagnostics(code, [
      lint(
        code.indexOf('widget.store.dispatch'),
        'widget.store.dispatch'.length,
      ),
    ]);
  }

  Future<void> test_widget_helperMethod_dispatchAndWait() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class SaveAction extends ReduxAction<int> {}

class Editor extends StatelessWidget {
  const Editor({super.key, required this.store});

  final Store<int> store;

  Future<void> save() => store.dispatchAndWait(SaveAction());

  @override
  Widget build(BuildContext context) => const Text('');
}
''';
    await assertDiagnostics(code, [
      lint(
        code.indexOf('store.dispatchAndWait'),
        'store.dispatchAndWait'.length,
      ),
    ]);
  }

  Future<void> test_widget_tearOff() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class Editor extends StatelessWidget {
  const Editor({super.key, required this.store});

  final Store<int> store;

  Object get onSave => store.dispatch;

  @override
  Widget build(BuildContext context) => const Text('');
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('store.dispatch'), 'store.dispatch'.length),
    ]);
  }

  Future<void> test_widget_cascade() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class SaveAction extends ReduxAction<int> {}

class Editor extends StatelessWidget {
  const Editor({super.key, required this.store});

  final Store<int> store;

  void save() {
    store..dispatch(SaveAction());
  }

  @override
  Widget build(BuildContext context) => const Text('');
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('dispatch(Save'), 'dispatch'.length),
    ]);
  }

  Future<void> test_widget_mockStore() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class Counter extends StatelessWidget {
  const Counter({super.key, required this.store});

  final MockStore<int> store;

  @override
  Widget build(BuildContext context) => Text('${store.state}');
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('store.state'), 'store.state'.length),
    ]);
  }

  Future<void> test_widget_closurePassedToOtherWidget() async {
    const code = r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class SaveAction extends ReduxAction<int> {}

class Editor extends StatelessWidget {
  const Editor({super.key, required this.store});

  final Store<int> store;

  @override
  Widget build(BuildContext context) =>
      Button(onTap: () => store.dispatch(SaveAction()));
}

class Button extends StatelessWidget {
  const Button({super.key, required this.onTap});

  final void Function() onTap;

  @override
  Widget build(BuildContext context) => const Text('');
}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('store.dispatch'), 'store.dispatch'.length),
    ]);
  }

  Future<void> test_vmFactory_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class LoadAction extends ReduxAction<int> {}

class CounterVm extends Vm {
  CounterVm({required this.count, required this.onLoad})
    : super(equals: [count]);

  final int count;
  final void Function() onLoad;
}

class CounterFactory extends VmFactory<int, Widget, CounterVm> {
  CounterFactory(this.store);

  final Store<int> store;

  @override
  CounterVm fromStore() => CounterVm(
    count: store.state,
    onLoad: () => store.dispatch(LoadAction()),
  );
}
''');
  }

  Future<void> test_plainClass_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

class LoadAction extends ReduxAction<int> {}

class Startup {
  Startup(this.store);

  final Store<int> store;

  int run() {
    store.dispatch(LoadAction());
    return store.state;
  }
}
''');
  }

  Future<void> test_storeConnector_closures_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class LoadAction extends ReduxAction<int> {}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
    onInit: (store) => store.dispatch(LoadAction()),
    onDispose: (store) {
      store.dispatch(LoadAction());
    },
    converter: (store) => store.state,
    builder: (context, count) => Text('$count'),
  );
}
''');
  }

  Future<void> test_storeConnector_nestedClosure_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class LoadAction extends ReduxAction<int> {}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<int, void Function()>(
    converter: (store) => () => store.dispatch(LoadAction()),
    builder: (context, onLoad) => const Text(''),
  );
}
''');
  }

  Future<void> test_storeProvider_passingStore_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

class App extends StatelessWidget {
  const App({super.key, required this.store});

  final Store<int> store;

  @override
  Widget build(BuildContext context) =>
      StoreProvider<int>(store: store, child: const Text(''));
}
''');
  }

  Future<void> test_storeFromAnotherLibrary_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:flutter/widgets.dart';

class Store {
  int get state => 0;
}

class Counter extends StatelessWidget {
  const Counter({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) => Text('${store.state}');
}
''');
  }

  Future<void> test_widgetFromAnotherLibrary_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

abstract class Widget {}

class Counter extends Widget {
  Counter(this.store);

  final Store<int> store;

  int get count => store.state;
}
''');
  }
}
