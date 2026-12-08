import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

// Tests for the public cache wrappers in lib/src/cache.dart that are not
// exercised elsewhere. Each test counts how many times the wrapped function
// runs, to check that results are computed once per state/parameter
// combination and recomputed when a state changes (compared by identity).

void main() {
  group('cache2states_3params', () {
    test('computes once per parameter combination and keeps all combinations '
        'while the states stay the same', () {
      var calls = 0;
      var selector = cache2states_3params(
        (List<String> names, int limit) =>
            (String start, String end, bool upper) {
              calls++;
              var result = names
                  .where((name) => name.startsWith(start) && name.endsWith(end))
                  .take(limit);
              return (upper ? result.map((name) => name.toUpperCase()) : result)
                  .toList();
            },
      );

      var names = ['anna', 'alma', 'bob', 'ada'];

      expect(selector(names, 10)('a', 'a', false), ['anna', 'alma', 'ada']);
      expect(calls, 1);

      // Same states and same parameters: served from the cache.
      expect(selector(names, 10)('a', 'a', false), ['anna', 'alma', 'ada']);
      expect(calls, 1);

      // Different parameters: a new combination is computed.
      expect(selector(names, 10)('a', 'a', true), ['ANNA', 'ALMA', 'ADA']);
      expect(calls, 2);
      expect(selector(names, 10)('b', 'b', false), ['bob']);
      expect(calls, 3);

      // Previous combinations are still cached (parameters compared by equality).
      var start = String.fromCharCodes([97]); // 'a', not a literal.
      expect(selector(names, 10)(start, 'a', false), ['anna', 'alma', 'ada']);
      expect(selector(names, 10)('a', 'a', true), ['ANNA', 'ALMA', 'ADA']);
      expect(calls, 3);
    });

    test('evicts all combinations when any of the states changes', () {
      var calls = 0;
      var selector = cache2states_3params(
        (List<int> numbers, int limit) => (int min, int max, int step) {
          calls++;
          return numbers
              .where((n) => n >= min && n <= max && n % step == 0)
              .take(limit)
              .toList();
        },
      );

      var numbers = [1, 2, 3, 4, 5, 6];
      expect(selector(numbers, 2)(1, 6, 2), [2, 4]);
      expect(selector(numbers, 2)(1, 6, 3), [3, 6]);
      expect(calls, 2);

      // A new state 1 that is equal but not identical forces recomputation.
      var sameContents = List<int>.of(numbers);
      expect(selector(sameContents, 2)(1, 6, 2), [2, 4]);
      expect(calls, 3);

      // The other combination was evicted too.
      expect(selector(sameContents, 2)(1, 6, 3), [3, 6]);
      expect(calls, 4);

      // Changing state 2 also evicts.
      expect(selector(sameContents, 3)(1, 6, 2), [2, 4, 6]);
      expect(calls, 5);
      expect(selector(sameContents, 3)(1, 6, 2), [2, 4, 6]);
      expect(calls, 5);
    });
  });

  group('cache3states', () {
    test('computes once and recomputes when any of the 3 states changes', () {
      var calls = 0;
      var selector = cache3states(
        (List<String> names, int limit, String prefix) => () {
          calls++;
          return names
              .where((name) => name.startsWith(prefix))
              .take(limit)
              .toList();
        },
      );

      var names = ['anna', 'alma', 'bob', 'ada'];

      expect(selector(names, 2, 'a')(), ['anna', 'alma']);
      expect(selector(names, 2, 'a')(), ['anna', 'alma']);
      expect(calls, 1);

      expect(selector(names, 3, 'a')(), ['anna', 'alma', 'ada']);
      expect(calls, 2);

      expect(selector(names, 3, 'b')(), ['bob']);
      expect(calls, 3);

      var otherNames = ['anna'];
      expect(selector(otherNames, 3, 'b')(), isEmpty);
      expect(calls, 4);

      expect(selector(otherNames, 3, 'b')(), isEmpty);
      expect(calls, 4);
    });
  });

  group('cache1state_0params_x', () {
    test('caches by state only and ignores the extra information', () {
      var calls = 0;
      var extrasSeen = <String>[];
      var selector = cache1state_0params_x(
        (List<int> numbers, String extra) => () {
          calls++;
          extrasSeen.add(extra);
          return '$extra:${numbers.length}';
        },
      );

      var numbers = [1, 2, 3];

      expect(selector(numbers, 'first')(), 'first:3');
      expect(calls, 1);

      // Same state, different extra: the cached result is returned as is.
      expect(selector(numbers, 'second')(), 'first:3');
      expect(calls, 1);

      // A new state recomputes, and the current extra is passed down.
      var otherNumbers = [1, 2];
      expect(selector(otherNumbers, 'third')(), 'third:2');
      expect(calls, 2);
      expect(selector(otherNumbers, 'fourth')(), 'third:2');
      expect(calls, 2);

      expect(extrasSeen, ['first', 'third']);
    });
  });

  group('cache2states_0params_x', () {
    test('caches by the 2 states only and ignores the extra information', () {
      var calls = 0;
      var selector = cache2states_0params_x(
        (List<int> numbers, int factor, String extra) => () {
          calls++;
          return '$extra:${numbers.map((n) => n * factor).toList()}';
        },
      );

      var numbers = [1, 2, 3];

      expect(selector(numbers, 2, 'a')(), 'a:[2, 4, 6]');
      expect(selector(numbers, 2, 'b')(), 'a:[2, 4, 6]');
      expect(calls, 1);

      // Changing state 2 recomputes.
      expect(selector(numbers, 3, 'c')(), 'c:[3, 6, 9]');
      expect(calls, 2);

      // Changing state 1 (by identity) recomputes.
      expect(selector(List<int>.of(numbers), 3, 'd')(), 'd:[3, 6, 9]');
      expect(calls, 3);
    });
  });

  group('cache3states_0params_x', () {
    test('caches by the 3 states only and ignores the extra information', () {
      var calls = 0;
      var selector = cache3states_0params_x(
        (List<int> numbers, int factor, int offset, String extra) => () {
          calls++;
          return '$extra:${numbers.map((n) => n * factor + offset).toList()}';
        },
      );

      var numbers = [1, 2];

      expect(selector(numbers, 2, 0, 'a')(), 'a:[2, 4]');
      expect(selector(numbers, 2, 0, 'b')(), 'a:[2, 4]');
      expect(calls, 1);

      expect(selector(numbers, 2, 1, 'c')(), 'c:[3, 5]');
      expect(calls, 2);

      expect(selector(numbers, 3, 1, 'd')(), 'd:[4, 7]');
      expect(calls, 3);

      var otherNumbers = [5];
      expect(selector(otherNumbers, 3, 1, 'e')(), 'e:[16]');
      expect(calls, 4);

      expect(selector(otherNumbers, 3, 1, 'f')(), 'e:[16]');
      expect(calls, 4);
    });
  });
}
