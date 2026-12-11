import 'package:example/sign_up/main.dart';
import 'package:example/sign_up/sign_up_actions.dart';
import 'package:example/sign_up/sign_up_api.dart';
import 'package:example/sign_up/sign_up_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

// Widget tests run on fake time, so the fake server's latency passes only
// when the test pumps it.
const _latency = Duration(milliseconds: 800);

void main() {
  group('The state', () {
    test('has an error for each wrong field', () {
      const empty = SignUpState();
      expect(empty.nameError, 'Enter your name.');
      expect(empty.emailError, 'Enter a valid email.');
      expect(empty.passwordError, 'Use 8 or more characters, with a number.');
      expect(empty.isValid, isFalse);

      const filled = SignUpState(
        name: 'Ana',
        email: 'ana@example.com',
        password: 'secret12',
      );
      expect(filled.nameError, isNull);
      expect(filled.emailError, isNull);
      expect(filled.passwordError, isNull);
      expect(filled.isValid, isTrue);

      expect(filled.copy(email: 'ana@').emailError, isNotNull);
      expect(filled.copy(password: 'secretsecret').passwordError, isNotNull);
      expect(filled.copy(password: 'short1').passwordError, isNotNull);
    });
  });

  group('The actions', () {
    late Store<SignUpState> store;

    setUp(
      () => store = createSignUpStore(api: SignUpApi(latency: Duration.zero)),
    );

    test('SignUpAction stops in before when a field is wrong', () async {
      await store.dispatchAndWait(SignUpAction());

      expect(store.state.showErrors, isTrue);
      expect(store.state.account, isNull);
      expect(
        store.exceptionFor(SignUpAction)?.message,
        'Fix the fields in red first.',
      );
    });

    test('SignUpAction creates the account, once per email', () async {
      store.dispatch(SetNameAction('Ana'));
      store.dispatch(SetEmailAction(' ana@example.com '));
      store.dispatch(SetPasswordAction('secret12'));

      await store.dispatchAndWait(SignUpAction());
      expect(store.state.account, 'ana@example.com');
      expect(store.isFailed(SignUpAction), isFalse);

      store.dispatch(StartOverAction());
      expect(store.state.account, isNull);
      expect(store.state.name, '');

      store.dispatch(SetNameAction('Ana again'));
      store.dispatch(SetEmailAction('ana@example.com'));
      store.dispatch(SetPasswordAction('secret12'));
      await store.dispatchAndWait(SignUpAction());
      expect(store.state.account, isNull);
      expect(
        store.exceptionFor(SignUpAction)?.message,
        'That email already has an account.',
      );
    });
  });

  testWidgets('The form shows errors only after the first try, and signs up', (
    tester,
  ) async {
    await tester.pumpWidget(SignUpApp(store: createSignUpStore()));
    expect(find.text('Enter your name.'), findsNothing);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter a valid email.'), findsOneWidget);
    expect(find.text('Fix the fields in red first.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name')), 'Ana');
    await tester.enterText(find.byKey(const Key('email')), 'taken@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'secret12');
    await tester.pump();
    expect(find.text('Enter your name.'), findsNothing);
    expect(find.text('Enter a valid email.'), findsNothing);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(_latency);
    expect(find.text('That email already has an account.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('email')), 'ana@example.com');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(_latency);
    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Your account is ana@example.com.'), findsOneWidget);

    await tester.tap(find.text('Start over'));
    await tester.pump();
    expect(find.byKey(const Key('name')), findsOneWidget);
    expect(find.text('Enter your name.'), findsNothing);
  });
}
