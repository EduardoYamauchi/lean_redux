import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'sign_up_api.dart';
import 'sign_up_page.dart';
import 'sign_up_state.dart';

/// A sign-up form with validation. Every keystroke is a sync action, the
/// error messages come from the state, and the async sign-up shows a spinner
/// and the server's answer with `isWaiting` and `exceptionFor`.
///
/// Run it with `flutter run -t lib/sign_up/main.dart`.
void main() => runApp(SignUpApp(store: createSignUpStore()));

Store<SignUpState> createSignUpStore({SignUpApi? api}) => Store<SignUpState>(
  initialState: const SignUpState(),
  // Actions reach the server through `env`, so tests can pass a fake.
  environment: api ?? SignUpApi(),
);

class SignUpApp extends StatelessWidget {
  const SignUpApp({super.key, required this.store});

  final Store<SignUpState> store;

  @override
  Widget build(BuildContext context) => StoreProvider<SignUpState>(
    store: store,
    child: MaterialApp(
      title: 'lean_redux sign up',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0175C2)),
      home: const SignUpConnector(),
    ),
  );
}
