import 'dart:async';

import 'package:devtools_app_shared/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux_devtools/src/controller.dart';
import 'package:lean_redux_devtools/src/view.dart';

import 'fake_connection.dart';

Future<(FakeConnection, LeanReduxController)> show(
  WidgetTester tester, {
  bool available = true,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final connection = FakeConnection();
  final controller = LeanReduxController(connection);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: themeFor(
        isDarkTheme: dark,
        ideTheme: IdeTheme(),
        theme: ThemeData(useMaterial3: true),
      ),
      home: Scaffold(body: LeanReduxView(controller: controller)),
    ),
  );
  if (available) {
    connection.available.value = true;
    await tester.pumpAndSettle();
  }
  return (connection, controller);
}

void main() {
  testWidgets('waits for a store', (tester) async {
    await show(tester, available: false);
    expect(
      find.text('Waiting for the app to create a lean_redux Store.'),
      findsOneWidget,
    );
  });

  testWidgets('shows the current state, then the actions', (tester) async {
    final (connection, _) = await show(tester);
    expect(find.text('Current state'), findsWidgets);
    expect(find.text('0  int', findRichText: true), findsOneWidget);
    expect(
      find.text('Dispatch an action in the app to see it here.'),
      findsOneWidget,
    );

    connection.send('dispatch', dispatchEvent(1, 'IncrementAction'));
    await tester.pump();
    expect(find.text('Actions (1)'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('4 dispatched · 1 running · 0 failed'), findsOneWidget);

    connection.send(
      'end',
      endEvent(1, 'IncrementAction', version: 2, changed: true),
    );
    await tester.pump();
    expect(find.text('2.5 ms'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });

  testWidgets('an action shows its state with the changes open', (
    tester,
  ) async {
    final (connection, _) = await show(tester);
    connection.versions = {2: counterState(1), 3: counterState(2)};
    connection
      ..send('dispatch', dispatchEvent(1, 'IncrementAction'))
      ..send('end', endEvent(1, 'IncrementAction', version: 2, changed: true))
      ..send('dispatch', dispatchEvent(2, 'IncrementAction'))
      ..send('end', endEvent(2, 'IncrementAction', version: 3, changed: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('action-0')));
    await tester.pumpAndSettle();
    expect(find.text('Action IncrementAction'), findsOneWidget);
    expect(find.text('Finished in 2.5 ms'), findsOneWidget);
    expect(
      find.text('State after this action. Changes are highlighted.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('counter: ', findRichText: true),
      findsOneWidget,
    );

    // Closing and opening the root hides and shows the fields.
    await tester.tap(find.byKey(const Key('node')));
    await tester.pump();
    expect(find.textContaining('counter: ', findRichText: true), findsNothing);
    await tester.tap(find.byKey(const Key('node')));
    await tester.pump();
    expect(
      find.textContaining('counter: ', findRichText: true),
      findsOneWidget,
    );

    // Back to the current state.
    await tester.tap(find.byKey(const Key('current-state')));
    await tester.pumpAndSettle();
    expect(find.text('Action IncrementAction'), findsNothing);
  });

  testWidgets('failed, swallowed, kept and running actions', (tester) async {
    final (connection, _) = await show(tester, dark: true);
    connection.versions = {1: counterState(0)};
    connection
      ..send('dispatch', dispatchEvent(1, 'SaveAction'))
      ..send(
        'end',
        endEvent(
          1,
          'SaveAction',
          version: 1,
          error: 'Name is required',
          userException: true,
        ),
      )
      ..send('dispatch', dispatchEvent(2, 'PingAction'))
      ..send(
        'end',
        endEvent(2, 'PingAction', version: 1, error: 'boom', swallowed: true),
      )
      ..send('dispatch', dispatchEvent(3, 'CrashAction'))
      ..send('end', endEvent(3, 'CrashAction', version: 1, error: 'StateError'))
      ..send('dispatch', dispatchEvent(4, 'SlowAction'));
    await tester.pump();
    expect(find.byIcon(Icons.error_outline), findsNWidgets(2));
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);

    Future<void> open(String action) async {
      await tester.tap(find.text(action));
      await tester.pump();
      await tester.pump();
    }

    await open('SaveAction');
    expect(find.text('Failed in 2.5 ms with a UserException'), findsOneWidget);
    expect(find.byKey(const Key('error')), findsOneWidget);
    expect(find.text('This action kept the state.'), findsOneWidget);

    await open('PingAction');
    expect(
      find.text('Finished in 2.5 ms. wrapError swallowed its error'),
      findsOneWidget,
    );

    await open('CrashAction');
    expect(find.text('Failed in 2.5 ms'), findsOneWidget);

    await open('SlowAction');
    expect(find.textContaining('Running since'), findsOneWidget);
    expect(find.text('Running. The state shows when it ends.'), findsOneWidget);
  });

  testWidgets('the state note while reading, when gone, and without before', (
    tester,
  ) async {
    final (connection, controller) = await show(tester);
    connection.versions = {3: counterState(2)};
    connection
      ..send('end', endEvent(1, 'GoneAction', version: 1, changed: true))
      ..send('end', endEvent(2, 'NewAction', version: 3, changed: true));
    await tester.pumpAndSettle();

    String note() =>
        tester.widget<Text>(find.byKey(const Key('state-note'))).data!;

    final gate = Completer<void>();
    connection.gate = gate.future;
    controller.select(controller.records.last);
    await tester.pump();
    expect(note(), 'Reading the state…');
    connection.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(note(), 'State after this action.');

    await tester.tap(find.text('GoneAction'));
    await tester.pumpAndSettle();
    expect(note(), startsWith('The app no longer has this state.'));
  });

  testWidgets('filter, clear, store picker and problems', (tester) async {
    final (connection, controller) = await show(tester);
    connection
      ..send('stores', {
        'stores': [
          {'id': 1, 'stateType': 'AppState'},
          {'id': 2, 'stateType': 'int'},
        ],
      })
      ..send('dispatch', dispatchEvent(1, 'AAction', store: 2))
      ..send('dispatch', dispatchEvent(2, 'BAction', store: 2));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('filter')), 'bact');
    await tester.pump();
    expect(find.text('Actions (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('store-picker')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Store 1 (AppState)').last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.storeId, 1);
    expect(find.text('Actions (0)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear')));
    await tester.pump();
    expect(controller.records, isEmpty);

    connection.failWith = Exception('gone');
    await controller.refreshState();
    await tester.pump();
    expect(find.textContaining('Could not read the state'), findsOneWidget);
  });

  testWidgets('a node without a value shows only its type', (tester) async {
    final connection = FakeConnection()..state = {'t': 'AppState', 'v': ''};
    final controller = LeanReduxController(connection);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LeanReduxView(controller: controller)),
      ),
    );
    connection.available.value = true;
    await tester.pumpAndSettle();
    expect(find.text('AppState', findRichText: true), findsOneWidget);
  });

  testWidgets('no state yet', (tester) async {
    final connection = FakeConnection();
    final controller = LeanReduxController(connection);
    addTearDown(controller.dispose);
    connection.send('dispatch', dispatchEvent(1, 'AAction'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LeanReduxView(controller: controller)),
      ),
    );
    expect(find.text('No state yet.'), findsOneWidget);
  });
}
