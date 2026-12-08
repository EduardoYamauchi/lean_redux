// The loading and error snippet at the top of the README, as written there.
// If you change it there, change it here too.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

// Not shown in the README: the state and the API.

@immutable
class AppState {
  const AppState({this.user = ''});

  final String user;

  AppState copy({String? user}) => AppState(user: user ?? this.user);
}

class Api {
  Completer<String> next = Completer<String>();

  Future<String> loadUser() => next.future;
}

final api = Api();

// ---- Shown in the README ------------------------------------------------

class LoadUserAction extends ReduxAction<AppState> {
  @override
  Future<AppState> reduce() async => state.copy(user: await api.loadUser());

  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      const UserException('Could not load the user');
}

class _Factory extends VmFactory<AppState, UserConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    user: state.user,
    isLoading: isWaiting(LoadUserAction),
    error: exceptionFor(LoadUserAction)?.message,
    onRetry: () => dispatch(LoadUserAction()),
  );
}

// ---- Not shown in the README, except UserWidget.build ---------------------

class UserConnector extends StatelessWidget {
  const UserConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<AppState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => UserWidget(
      user: vm.user,
      isLoading: vm.isLoading,
      error: vm.error,
      onRetry: vm.onRetry,
    ),
  );
}

class _Vm extends Vm {
  _Vm({
    required this.user,
    required this.isLoading,
    required this.error,
    required this.onRetry,
  }) : super(equals: [user, isLoading, error]);

  final String user;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
}

class UserWidget extends StatelessWidget {
  const UserWidget({
    super.key,
    required this.user,
    required this.isLoading,
    required this.error,
    required this.onRetry,
  });

  final String user;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Text('Loading...');
    if (error != null) return Button(error!, onTap: onRetry);
    return Text(user);
  }
}

class Button extends StatelessWidget {
  const Button(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: onTap, child: Text(label));
}

void main() {
  testWidgets('Async at the top of the README: loading, error, retry, data', (
    tester,
  ) async {
    final store = Store<AppState>(initialState: const AppState());
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StoreProvider<AppState>(
          store: store,
          child: const UserConnector(),
        ),
      ),
    );

    // Loading.
    unawaited(store.dispatchAndWait(LoadUserAction()));
    await tester.pumpAndSettle();
    expect(find.text('Loading...'), findsOneWidget);

    // The API fails: the widget shows the error, the state has no error field.
    api.next.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load the user'), findsOneWidget);
    expect(store.state.user, '');

    // A tap on the error retries. The error clears as soon as it dispatches.
    api.next = Completer<String>();
    await tester.tap(find.text('Could not load the user'));
    await tester.pumpAndSettle();
    expect(find.text('Loading...'), findsOneWidget);

    api.next.complete('Ada');
    await tester.pumpAndSettle();
    expect(find.text('Ada'), findsOneWidget);
    expect(store.isFailed(LoadUserAction), isFalse);
  });
}
