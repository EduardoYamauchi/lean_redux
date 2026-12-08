import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class AddAction extends ReduxAction<int> {
  final int amount;

  AddAction(this.amount);

  @override
  int reduce() => state + amount;
}

/// An async action that finishes only when [completer] completes.
class AddLaterAction extends ReduxAction<int> {
  final int amount;
  final Completer<void> completer;

  AddLaterAction(this.amount, this.completer);

  @override
  Future<int> reduce() async {
    await completer.future;
    return state + amount;
  }
}

class FailingAction extends ReduxAction<int> {
  @override
  int reduce() => throw const UserException('failed');
}

class PairVm extends Vm {
  final int number;
  final String text;

  PairVm(this.number, this.text) : super(equals: [number, text]);
}

class OtherPairVm extends Vm {
  final int number;
  final String text;

  OtherPairVm(this.number, this.text) : super(equals: [number, text]);
}

class FunctionVm extends Vm {
  FunctionVm(VoidCallback callback) : super(equals: [callback]);
}

class CounterVm extends Vm {
  final int counter;
  final VoidCallback onSave;

  CounterVm({required this.counter, required this.onSave})
    : super(equals: [counter]);
}

/// A factory whose callback reads the created view-model through `vm`.
class CounterFactory extends VmFactory<int, Widget, CounterVm> {
  final List<int> saved;

  CounterFactory(this.saved);

  @override
  CounterVm fromStore() =>
      CounterVm(counter: state * 10, onSave: () => saved.add(vm.counter));
}

class NullFactory extends VmFactory<int, Widget, CounterVm> {
  @override
  CounterVm? fromStore() => null;
}

/// A factory that reads `vm` while the view-model is still being created.
class EarlyVmFactory extends VmFactory<int, Widget, CounterVm> {
  @override
  CounterVm fromStore() => vm;
}

class LabelWidget extends StatelessWidget {
  final String label;

  const LabelWidget(this.label);

  @override
  Widget build(BuildContext context) => Text(label);
}

class LabelVm extends Vm {
  final String label;

  LabelVm(this.label) : super(equals: [label]);
}

class LabelFactory extends VmFactory<int, LabelWidget, LabelVm> {
  LabelFactory([LabelWidget? widget]) : super(widget);

  @override
  LabelVm fromStore() => LabelVm(connector.label);
}

/// A minimal factory, used to call the VmFactory methods directly.
class ProbeFactory extends VmFactory<int, Widget, CounterVm> {
  @override
  CounterVm fromStore() => CounterVm(counter: state, onSave: () {});
}

ProbeFactory createProbe(Store<int> store) {
  final factory = ProbeFactory();
  Vm.createFrom(store, factory);
  return factory;
}

void main() {
  group('Vm', () {
    test('createFrom returns the view-model created from the store state', () {
      final store = Store<int>(initialState: 4);
      final saved = <int>[];

      final vm = Vm.createFrom(store, CounterFactory(saved));

      expect(vm.counter, 40);
      vm.onSave();
      expect(saved, [40]);
    });

    test('equals cannot contain functions', () {
      expect(
        () => FunctionVm(() {}),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            startsWith("ViewModel equals can't contain field of type Function"),
          ),
        ),
      );
    });

    test('equal view-models have the same hashCode', () {
      expect(PairVm(1, 'a'), PairVm(1, 'a'));
      expect(PairVm(1, 'a').hashCode, PairVm(1, 'a').hashCode);

      expect(PairVm(1, 'a'), isNot(PairVm(2, 'a')));
      expect(PairVm(1, 'a').hashCode, isNot(PairVm(2, 'a').hashCode));

      // Same fields, but different runtime types.
      expect(PairVm(1, 'a'), isNot(OtherPairVm(1, 'a')));
    });

    test('toString lists the runtime type and the equals fields', () {
      expect(PairVm(1, 'a').toString(), 'PairVm{1, a}');
    });
  });

  group('VmFactory.connector', () {
    test('returns the widget passed to the factory', () {
      final store = Store<int>(initialState: 0);
      const widget = LabelWidget('hello');

      final vm = Vm.createFrom(store, LabelFactory(widget));

      expect(vm.label, 'hello');
    });

    test('throws if the widget was not passed to the factory', () {
      final store = Store<int>(initialState: 0);

      expect(
        () => Vm.createFrom(store, LabelFactory()),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            startsWith('To use the `connector` field you must pass it'),
          ),
        ),
      );
    });
  });

  group('VmFactory.vm and ifVmIsNull', () {
    test('throw before the view-model is created', () {
      final factory = ProbeFactory();

      expect(
        () => factory.vm,
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            contains("before it's created and returned by the fromStore"),
          ),
        ),
      );
      expect(() => factory.ifVmIsNull, throwsA(isA<StoreException>()));
    });

    test('vm throws when read from inside fromStore', () {
      final store = Store<int>(initialState: 0);

      expect(
        () => Vm.createFrom(store, EarlyVmFactory()),
        throwsA(isA<StoreException>()),
      );
    });

    test('vm returns the created view-model', () {
      final store = Store<int>(initialState: 3);
      final factory = ProbeFactory();

      final vm = Vm.createFrom(store, factory);

      expect(factory.vm, same(vm));
      expect(factory.ifVmIsNull, isFalse);
    });

    test('vm throws when fromStore returned null', () {
      final store = Store<int>(initialState: 3);
      final factory = NullFactory();
      final connector = StoreConnector<int, CounterVm?>(
        vm: () => factory,
        builder: (context, vm) => const SizedBox(),
      );

      expect(connector.getLatestModel(store), isNull);

      expect(factory.ifVmIsNull, isTrue);
      expect(
        () => factory.vm,
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            "You can't reference the view-model, because it's null.",
          ),
        ),
      );
    });
  });

  group('VmFactory store access', () {
    test('state is frozen, while currentState follows the store', () {
      final store = Store<int>(initialState: 1);
      final factory = createProbe(store);

      store.dispatch(AddAction(1));

      expect(factory.state, 1);
      expect(factory.currentState(), 2);
    });

    test('env, prop and setProp use the store', () {
      final store = Store<int>(initialState: 1, environment: 'production');
      final factory = createProbe(store);

      expect(factory.env, 'production');

      factory.setProp('key', 42);

      expect(factory.prop<int>('key'), 42);
      expect(store.prop<int>('key'), 42);
    });

    test(
      'dispatch, dispatchSync and dispatchAndWait dispatch to the store',
      () async {
        final store = Store<int>(initialState: 0);
        final factory = createProbe(store);

        factory.dispatch(AddAction(1));
        expect(store.state, 1);

        final status = factory.dispatchSync(AddAction(2));
        expect(status.isCompletedOk, isTrue);
        expect(store.state, 3);

        final completer = Completer<void>();
        final future = factory.dispatchAndWait(AddLaterAction(4, completer));
        expect(store.state, 3);

        completer.complete();
        expect((await future).isCompletedOk, isTrue);
        expect(store.state, 7);
      },
    );

    test('isWaiting is true while the async action runs', () async {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);
      final completer = Completer<void>();

      final future = store.dispatchAndWait(AddLaterAction(1, completer));
      expect(factory.isWaiting(AddLaterAction), isTrue);

      completer.complete();
      await future;
      expect(factory.isWaiting(AddLaterAction), isFalse);
    });

    test('isFailed, exceptionFor and clearExceptionFor', () {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);

      expect(factory.isFailed(FailingAction), isFalse);

      store.dispatch(FailingAction());

      expect(factory.isFailed(FailingAction), isTrue);
      expect(factory.exceptionFor(FailingAction)?.message, 'failed');

      factory.clearExceptionFor(FailingAction);

      expect(factory.isFailed(FailingAction), isFalse);
      expect(factory.exceptionFor(FailingAction), isNull);
    });

    test('waitCondition completes when the condition is met', () async {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);

      final future = factory.waitCondition((state) => state == 2);
      store.dispatch(AddAction(1));
      store.dispatch(AddAction(1));

      final action = await future;
      expect(action, isA<AddAction>());
      expect(store.state, 2);
    });

    test('waitAllActions throws for an empty list', () {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);

      expect(
        () => factory.waitAllActions([]),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            'You have to provide a non-empty list of actions.',
          ),
        ),
      );
    });

    test('waitAllActions completes when all given actions finish', () async {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);
      final completer1 = Completer<void>();
      final completer2 = Completer<void>();
      final action1 = AddLaterAction(1, completer1);
      final action2 = AddLaterAction(10, completer2);
      var done = false;

      store.dispatch(action1);
      store.dispatch(action2);
      final future = factory
          .waitAllActions([action1, action2])
          .then((_) => done = true);

      completer1.complete();
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);

      completer2.complete();
      await future;
      expect(done, isTrue);
      expect(store.state, 11);
    });

    test('waitAllActions with completeImmediately completes even if no action '
        'is in progress', () async {
      final store = Store<int>(initialState: 0);
      final factory = createProbe(store);

      await factory.waitAllActions([AddAction(1)], completeImmediately: true);

      expect(
        () => factory.waitAllActions([AddAction(1)]),
        throwsA(
          isA<StoreException>().having(
            (e) => e.msg,
            'msg',
            startsWith('None of the given actions were in progress'),
          ),
        ),
      );
    });
  });
}
