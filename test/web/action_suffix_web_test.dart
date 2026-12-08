@TestOn('browser')
library;

// The same checks as test/action_suffix_test.dart, compiled for the web.
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

class IncrementAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

// Breaks the naming rule on purpose.
class Increment extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class GenericAction<T> extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

void main() {
  test('An action whose name ends with Action is dispatched', () {
    final store = Store<int>(initialState: 0);

    store.dispatch(IncrementAction());
    store.dispatch(IncrementAction());

    expect(store.state, 2);
  });

  test('Type arguments are not part of the name', () {
    final store = Store<int>(initialState: 0);

    store.dispatch(GenericAction<String>());

    expect(store.state, 1);
  });

  test('Dispatching an action whose name does not end with Action fails', () {
    final store = Store<int>(initialState: 0);

    expect(
      () => store.dispatch(Increment()),
      throwsA(
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          'Every action class name must end with "Action". '
              'Rename Increment to IncrementAction.',
        ),
      ),
    );
    expect(store.state, 0);
  });
}
