import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  group('Event without value and without generic type', () {
    test('Consuming returns true once, and false after it is spent.', () {
      final evt = Event();

      expect(evt.isNotSpent, isTrue);
      expect(evt.state, true);

      expect(evt.consume(), true);

      expect(evt.isSpent, isTrue);
      expect(evt.state, false);
      expect(evt.consume(), false);
    });

    test('A spent event has state false.', () {
      expect(Event.spent().state, false);
      expect(Event.spent().consume(), false);
    });
  });

  group('Event.toString', () {
    test('Shows the state, and whether the event is spent.', () {
      expect(Event<int>(42).toString(), 'Event(42)');
      expect(Event<int>.spent().toString(), 'Event(null, spent)');
      expect(Event().toString(), 'Event(true)');

      final evt = Event<String>('text')..consume();
      expect(evt.toString(), 'Event(null, spent)');
    });
  });

  group('Event equality', () {
    test('Spent events are equal, and all events have the same hashCode.', () {
      expect(Event<int>.spent(), Event<int>.spent());
      expect(Event<int>(1) == Event<int>(1), isFalse);
      expect(Event<int>(1) == Event<int>.spent(), isFalse);
      final Object otherType = Event<String>.spent();
      expect(Event<int>.spent() == otherType, isFalse);

      expect(Event<int>(1).hashCode, Event<int>.spent().hashCode);
      expect(Event<String>('a').hashCode, 0);
    });
  });

  group('Event.from', () {
    test('Consumes the first event while it is not spent, '
        'then the second one, then returns null.', () {
      final evt1 = Event<int>(1);
      final evt2 = Event<int>(2);

      final multiple = Event<int>.from(evt1, evt2);

      expect(multiple, isA<EventMultiple<int>>());
      expect(multiple.isSpent, isFalse);
      expect(multiple.state, 1);

      expect(multiple.consume(), 1);
      expect(evt1.isSpent, isTrue);
      expect(evt2.isSpent, isFalse);
      expect(multiple.isSpent, isFalse);
      expect(multiple.state, 2);

      expect(multiple.consume(), 2);
      expect(evt2.isSpent, isTrue);
      expect(multiple.isSpent, isTrue);
      expect(multiple.state, isNull);

      expect(multiple.consume(), isNull);
    });

    test('Consumes the second event when the first one is already spent.', () {
      final multiple = Event<int>.from(Event<int>.spent(), Event<int>(2));

      expect(multiple.consume(), 2);
      expect(multiple.isSpent, isTrue);
    });

    test('For events without value and generic type, consumes the second '
        'event when the first one is spent.', () {
      final evt1 = Event.spent();
      final evt2 = Event();

      expect(Event.consumeFrom(evt1, evt2), true);
      expect(evt2.isSpent, isTrue);
    });
  });

  group('EventMultiple', () {
    test('Null sub-events are treated as spent events.', () {
      final bothNull = EventMultiple<int>(null, null);

      expect(bothNull.evt1.isSpent, isTrue);
      expect(bothNull.evt2.isSpent, isTrue);
      expect(bothNull.isSpent, isTrue);
      expect(bothNull.state, isNull);
      expect(bothNull.consume(), isNull);

      final secondNull = EventMultiple<int>(Event<int>(7), null);
      expect(secondNull.isSpent, isFalse);
      expect(secondNull.consume(), 7);
      expect(secondNull.isSpent, isTrue);
    });
  });
}
