import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class AddAction extends ReduxAction<int> {
  final int amount;

  AddAction(this.amount);

  @override
  int reduce() => state + amount;
}

/// Passed as the `debug` parameter, so its type shows up in error messages.
class DebugMarker {}

Widget counter({Object? debug}) => Directionality(
  textDirection: TextDirection.ltr,
  child: StoreConnector<int, int>(
    converter: (store) => store.state,
    debug: debug,
    builder: (context, value) => Text('$value'),
  ),
);

void main() {
  testWidgets(
    'a StoreConnector without a StoreProvider throws a StoreException '
    'naming the missing widget',
    (tester) async {
      await tester.pumpWidget(counter(debug: DebugMarker()));

      expect(
        tester.takeException(),
        isA<StoreException>().having(
          (e) => e.msg,
          'msg',
          allOf(
            contains('No StoreProvider<int> found.'),
            contains('(debug info: DebugMarker)'),
            contains('Wrapping your MaterialApp with the StoreProvider<St>'),
          ),
        ),
      );
    },
  );

  testWidgets('a StoreConnector of the wrong state type throws', (
    tester,
  ) async {
    await tester.pumpWidget(
      StoreProvider<String>(
        store: Store<String>(initialState: 'a'),
        child: counter(),
      ),
    );

    expect(
      tester.takeException(),
      isA<StoreException>().having(
        (e) => e.msg,
        'msg',
        contains('No StoreProvider<int> found.'),
      ),
    );
  });

  testWidgets('StoreConnectors show the state and follow its changes', (
    tester,
  ) async {
    final store = Store<int>(initialState: 1);
    await tester.pumpWidget(StoreProvider<int>(store: store, child: counter()));
    expect(find.text('1'), findsOneWidget);

    store.dispatch(AddAction(2));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets(
    'dependents rebuild only when the provider gets a different store',
    (tester) async {
      final store1 = Store<int>(initialState: 1);
      final store2 = Store<int>(initialState: 2);
      var builds = 0;

      // The same widget instance is used in every pump, so it is only rebuilt
      // when the provider notifies it.
      final child = Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) {
            builds++;
            return StoreConnector<int, int>(
              converter: (store) => store.state,
              builder: (context, value) => Text('$value'),
            );
          },
        ),
      );

      await tester.pumpWidget(StoreProvider<int>(store: store1, child: child));
      expect(find.text('1'), findsOneWidget);
      expect(builds, 1);

      await tester.pumpWidget(StoreProvider<int>(store: store2, child: child));
      expect(find.text('2'), findsOneWidget);

      await tester.pumpWidget(StoreProvider<int>(store: store2, child: child));
      expect(find.text('2'), findsOneWidget);
    },
  );
}
