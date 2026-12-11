// Test methods are named test_..., as test_reflective_loader expects.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:lean_redux_lints/lean_redux_lints.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import 'lean_redux_stub.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ActionNameSuffixTest);
  });
}

@reflectiveTest
class ActionNameSuffixTest extends AnalysisRuleTest with LeanReduxPackage {
  @override
  void setUp() {
    rule = ActionNameSuffix();
    addLeanReduxPackage();
    super.setUp();
  }

  Future<void> test_directSubclass_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

class LoadTodos extends ReduxAction<int> {}
''';
    await assertDiagnostics(code, [
      lint(
        code.indexOf('LoadTodos'),
        'LoadTodos'.length,
        messageContainsAll: ["'LoadTodos'"],
        correctionContains: 'LoadTodosAction',
      ),
    ]);
  }

  Future<void> test_directSubclass_goodName() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

class LoadTodosAction extends ReduxAction<int> {}
''');
  }

  Future<void> test_indirectSubclass_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

abstract class AppAction extends ReduxAction<int> {}

class SaveTodo extends AppAction {}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('SaveTodo'), 'SaveTodo'.length),
    ]);
  }

  Future<void> test_indirectSubclass_goodName() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

abstract class AppAction extends ReduxAction<int> {}

class SaveTodoAction extends AppAction {}
''');
  }

  Future<void> test_twoLevelsDeep_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

abstract class AppAction extends ReduxAction<int> {}

class LoadAction extends AppAction {}

class Reload extends LoadAction {}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('Reload'), 'Reload'.length),
    ]);
  }

  Future<void> test_privateClass_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

class _Load extends ReduxAction<int> {}

Object create() => _Load();
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('_Load'), '_Load'.length),
    ]);
  }

  Future<void> test_privateClass_goodName() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

class _LoadAction extends ReduxAction<int> {}

Object create() => _LoadAction();
''');
  }

  Future<void> test_abstractClass_skipped() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

abstract class BaseLoader extends ReduxAction<int> {}
''');
  }

  Future<void> test_mixin_skipped() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

mixin Loading on ReduxAction<int> {}
''');
  }

  Future<void> test_withMixin_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

mixin Loading on ReduxAction<int> {}

class Fetch extends ReduxAction<int> with Loading {}
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('Fetch'), 'Fetch'.length),
    ]);
  }

  Future<void> test_classTypeAlias_badName() async {
    const code = r'''
import 'package:lean_redux/lean_redux.dart';

mixin Loading on ReduxAction<int> {}

class Fetch = ReduxAction<int> with Loading;
''';
    await assertDiagnostics(code, [
      lint(code.indexOf('Fetch'), 'Fetch'.length),
    ]);
  }

  Future<void> test_reduxActionFromAnotherLibrary_notReported() async {
    await assertNoDiagnostics(r'''
abstract class ReduxAction<St> {}

class LoadTodos extends ReduxAction<int> {}
''');
  }

  Future<void> test_unrelatedClass_notReported() async {
    await assertNoDiagnostics(r'''
import 'package:lean_redux/lean_redux.dart';

class TodoRepository {
  Store<int>? store;
}
''');
  }
}
