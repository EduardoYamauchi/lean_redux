/// Test tools for lean_redux apps.
///
/// Import this library from tests only, next to
/// `package:lean_redux/lean_redux.dart`:
///
/// ```dart
/// import 'package:lean_redux/lean_redux.dart';
/// import 'package:lean_redux/testing.dart';
/// ```
///
/// It adds the [StoreTesting] members to [Store] (`waitCondition`,
/// `waitActions`, `dispatchSync`, `dispatchAll` and others), and the
/// [MockStore], [StoreTester], [ConnectorTester], [TestInfo] and
/// [UpdateStateAction] classes.
library;

import 'lean_redux.dart';

export 'src/connector_tester.dart';
export 'src/store.dart'
    show MockAction, MockStore, StoreTesting, UpdateStateAction;
export 'src/store_tester.dart';
export 'src/test_info.dart';
