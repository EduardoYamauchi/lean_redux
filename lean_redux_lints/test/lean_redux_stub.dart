import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';

/// A small stand-in for package:lean_redux, with only the parts the rules
/// look at. The rules match classes by name and package, so the stub must
/// live in a package named lean_redux.
const leanReduxStub = r'''
import 'package:flutter/widgets.dart';

abstract class ReduxAction<St> {
  St? get state => null;
}

class Store<St> {
  Store({required St initialState});

  St get state => throw UnimplementedError();

  void dispatch(ReduxAction<St> action) {}

  Future<void> dispatchAndWait(ReduxAction<St> action) async {}
}

class MockStore<St> extends Store<St> {
  MockStore({required super.initialState});
}

abstract class Vm {
  Vm({List<Object?> equals = const []});
}

abstract class VmFactory<St, T extends Widget?, Model extends Vm> {
  St get state => throw UnimplementedError();

  void dispatch(ReduxAction<St> action) {}

  Model? fromStore();
}

class StoreConnector<St, Model> extends StatefulWidget {
  const StoreConnector({
    super.key,
    required this.builder,
    this.vm,
    this.converter,
    this.onInit,
    this.onDispose,
  });

  final Widget Function(BuildContext context, Model vm) builder;
  final VmFactory<St, dynamic, dynamic> Function()? vm;
  final Model Function(Store<St> store)? converter;
  final void Function(Store<St> store)? onInit;
  final void Function(Store<St> store)? onDispose;

  @override
  State<StoreConnector<St, Model>> createState() => throw UnimplementedError();
}

class StoreProvider<St> extends InheritedWidget {
  StoreProvider({required Store<St> store, required Widget child});

  static Store<St> of<St>(BuildContext context) => throw UnimplementedError();
}
''';

/// Adds the lean_redux stub and the mock Flutter package to rule tests.
mixin LeanReduxPackage on AnalysisRuleTest {
  @override
  bool get addFlutterPackageDep => true;

  /// Writes the lean_redux stub. Call it in `setUp`, before `super.setUp`.
  void addLeanReduxPackage() {
    newPackage('lean_redux').addFile('lib/lean_redux.dart', leanReduxStub);
  }
}
