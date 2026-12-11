import 'package:example/counter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Widget tests run on fake time, so the fake server's latency passes only
// when the test pumps it.
const _latency = Duration(milliseconds: 600);

void main() {
  Future<void> increment(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Increment'));
    await tester.pump();
  }

  testWidgets('Tapping + counts, shows a spinner, then the fact', (
    tester,
  ) async {
    await tester.pumpWidget(CounterApp(store: createCounterStore()));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Tap + to count.'), findsOneWidget);

    await increment(tester);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(_latency);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('1 is neither prime nor composite.'), findsOneWidget);
  });

  testWidgets('A failed load shows the error, and Retry loads the fact', (
    tester,
  ) async {
    final store = createCounterStore();
    await tester.pumpWidget(CounterApp(store: store));

    for (var i = 0; i < 5; i++) {
      await increment(tester);
      await tester.pump(_latency);
    }
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Could not load a fact about 5.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(_latency);
    expect(find.text('5 is a prime number.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('A fact that arrives after the counter moved is dropped', (
    tester,
  ) async {
    final store = createCounterStore();
    await tester.pumpWidget(CounterApp(store: store));

    await increment(tester);
    await tester.pump(_latency ~/ 2);
    await increment(tester);

    // The fact about 1 arrives now, but the counter is already 2.
    await tester.pump(_latency ~/ 2);
    expect(store.state.fact, 'Tap + to count.');

    await tester.pump(_latency ~/ 2);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('2 is a prime number.'), findsOneWidget);
  });

  test('The fake server has a fact for each number', () async {
    final facts = NumberFacts(latency: Duration.zero);
    expect(await facts.about(4), '4 is 2 squared.');
    expect(await facts.about(6), '6 is a perfect number.');
    expect(await facts.about(7), '7 is a prime number.');
    expect(await facts.about(8), '8 is even, and not prime.');
    expect(await facts.about(15).catchError((_) => 'failed'), 'failed');
    expect(await facts.about(15), '15 is odd, and not prime.');
  });
}
