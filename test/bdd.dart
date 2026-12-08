import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Minimal Given/When/Then helper, so tests read as scenarios without
/// depending on an external BDD package.
///
/// ```dart
/// Bdd(feature)
///     .scenario('Debounce')
///     .given('An action with the Debounce mixin')
///     .when('It is dispatched twice quickly')
///     .then('It runs once')
///     .run((_) async { ... });
/// ```
class BddFeature {
  const BddFeature(this.name);

  final String name;
}

class Bdd {
  Bdd(this.feature);

  final BddFeature feature;
  String _scenario = '';
  final List<String> _steps = [];

  Bdd scenario(String text) {
    _scenario = text;
    return this;
  }

  Bdd given(String text) => _step('Given', text);

  Bdd when(String text) => _step('When', text);

  Bdd then(String text) => _step('Then', text);

  Bdd and(String text) => _step('And', text);

  /// Notes are documentation only.
  Bdd note(String text) => this;

  /// Registers the scenario as a test. The argument passed to [body] is unused,
  /// and exists only to keep the `(_) async { ... }` call style.
  void run(FutureOr<void> Function(Object? context) body) {
    final steps = _steps.join('\n');
    test('${feature.name}: $_scenario', () async {
      try {
        await body(null);
      } catch (_) {
        // Print the scenario steps so a failure is easy to read.
        printOnFailure(steps);
        rethrow;
      }
    });
  }

  Bdd _step(String keyword, String text) {
    _steps.add('$keyword $text');
    return this;
  }
}
