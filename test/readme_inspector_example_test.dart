// The "Inspecting the state" snippet of the README, as written there.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class AppState with Diagnosticable {
  const AppState({this.counter = 0});
  final int counter;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IntProperty('counter', counter));
  }
}

void main() {
  testWidgets('Inspecting the state: the inspector expands the state fields', (
    tester,
  ) async {
    final store = Store<AppState>(initialState: const AppState(counter: 3));
    await tester.pumpWidget(
      StoreProvider<AppState>(store: store, child: const SizedBox()),
    );

    final provider = tester.element(find.byType(StoreProvider<AppState>));
    final state = provider.toDiagnosticsNode().getProperties().firstWhere(
      (property) => property.name == 'state',
    );

    // The inspector serializes one level of a Diagnosticable value.
    final json = state.toJsonMap(
      const DiagnosticsSerializationDelegate(subtreeDepth: 1),
    );
    expect(state.value, isA<Diagnosticable>());
    expect(state.toDescription(), contains('counter: 3'));
    expect(json['description'], contains('counter: 3'));
  });
}
