import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  test(
    'Log sends one message when the action starts and one when it ends.',
    () async {
      final messages = <String>[];
      final store = Store<int>(
        initialState: 0,
        actionObservers: [
          Log(output: messages.add, formatter: Log.verySimpleFormatter),
        ],
      );

      store.dispatch(IncrementAction());

      expect(messages, ['IncrementAction INI', 'IncrementAction END']);
    },
  );

  test('Log uses the multi-line formatter.', () {
    final messages = <String>[];
    final log = Log<int>(
      output: messages.add,
      formatter: Log.multiLineFormatter,
    );

    log.observe(IncrementAction(), 7, ini: true);

    expect(
      messages.single,
      startsWith('{\n  7) IncrementAction,\n  St: null,'),
    );
  });

  test('Log without output does not throw.', () {
    final store = Store<int>(initialState: 0, actionObservers: [Log()]);
    store.dispatch(IncrementAction());
    expect(store.state, 1);
  });

  test('Log.printer prints to the console.', () {
    final printed = <String>[];
    final log = Log<int>.printer(formatter: Log.verySimpleFormatter);
    final action = IncrementAction();

    runZonedPrint(() => log.observe(action, 1, ini: false), printed.add);

    expect(printed, ['IncrementAction END']);
  });
}

void runZonedPrint(void Function() body, void Function(String) onPrint) {
  Zone.current
      .fork(
        specification: ZoneSpecification(
          print: (self, parent, zone, line) => onPrint(line),
        ),
      )
      .run(body);
}

class IncrementAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;

  @override
  String toString() => 'IncrementAction';
}
