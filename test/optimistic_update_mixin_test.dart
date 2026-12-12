import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

import 'bdd.dart';

void main() {
  var feature = const BddFeature('Optimistic update actions');

  Bdd(feature)
      .scenario('The state changes before the save completes.')
      .given('An action with OptimisticUpdate whose save is pending')
      .when('The action is dispatched')
      .then('The state already has the new value')
      .run((_) async {
        final store = Store<int>(initialState: 1);
        final save = Completer<void>();
        final action = SetValueAction(10, onSave: (_) => save.future);

        final done = store.dispatchAndWait(action);
        await Future<void>.delayed(Duration.zero);
        expect(store.state, 10);

        save.complete();
        await done;
        expect(store.state, 10);
        expect(action.saved, [10]);
      });

  Bdd(feature)
      .scenario('The state rolls back when the save fails.')
      .given('An action with OptimisticUpdate whose save throws')
      .when('The action is dispatched')
      .then('The state goes back to the initial value')
      .run((_) async {
        final store = Store<int>(initialState: 1);
        await store.dispatchAndWait(
          SetValueAction(10, onSave: (_) async => throw Exception('offline')),
        );
        expect(store.state, 1);
      });

  Bdd(feature)
      .scenario('No rollback when the state changed during the save.')
      .given('An action with OptimisticUpdate whose save throws')
      .when('Another change happens while the save is pending')
      .then('The other change is kept')
      .run((_) async {
        final store = Store<int>(initialState: 1);
        final save = Completer<void>();

        final done = store.dispatchAndWait(
          SetValueAction(10, onSave: (_) => save.future),
        );
        await Future<void>.delayed(Duration.zero);
        store.dispatch(UpdateStateAction<int>.withReducer((_) => 20));

        save.completeError(Exception('offline'));
        await done;
        expect(store.state, 20);
      });

  Bdd(feature)
      .scenario('The reloaded value is applied after a successful save.')
      .given('An action with OptimisticUpdate that reloads from the server')
      .when('The save succeeds')
      .then('The state has the reloaded value')
      .run((_) async {
        final store = Store<int>(initialState: 1);
        await store.dispatchAndWait(SetValueAction(10, reloaded: 11));
        expect(store.state, 11);
      });

  test(
    'The reloaded value wins over the rollback when the save fails.',
    () async {
      final store = Store<int>(initialState: 1);
      await store.dispatchAndWait(
        SetValueAction(
          10,
          onSave: (_) async => throw Exception('offline'),
          reloaded: 11,
        ),
      );
      expect(store.state, 11);
    },
    skip:
        'Known issue, from before lean_redux 2.0.0: the rollback state '
        'is computed before the reload in `finally`, and is returned after it, '
        'so the reloaded value is lost (the state ends as 1).',
  );
}

class SetValueAction extends ReduxAction<int> with OptimisticUpdate<int> {
  SetValueAction(this.value, {this.onSave, this.reloaded});

  final int value;
  final Future<void> Function(Object?)? onSave;
  final int? reloaded;
  final saved = <Object?>[];

  @override
  Object? newValue() => value;

  @override
  Object? getValueFromState(int state) => state;

  @override
  int applyState(Object? value, int state) => value as int;

  @override
  Future<void> saveValue(Object? newValue) async {
    saved.add(newValue);
    await onSave?.call(newValue);
  }

  @override
  Future<Object?> reloadValue() async =>
      reloaded ?? (throw UnimplementedError());
}
