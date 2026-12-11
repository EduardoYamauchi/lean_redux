import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

import 'sign_up_actions.dart';
import 'sign_up_state.dart';

class SignUpConnector extends StatelessWidget {
  const SignUpConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<SignUpState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => SignUpPage(
      nameError: vm.nameError,
      emailError: vm.emailError,
      passwordError: vm.passwordError,
      isSending: vm.isSending,
      error: vm.error,
      account: vm.account,
      onName: vm.onName,
      onEmail: vm.onEmail,
      onPassword: vm.onPassword,
      onSignUp: vm.onSignUp,
      onStartOver: vm.onStartOver,
    ),
  );
}

class _Factory extends VmFactory<SignUpState, SignUpConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    nameError: state.showErrors ? state.nameError : null,
    emailError: state.showErrors ? state.emailError : null,
    passwordError: state.showErrors ? state.passwordError : null,
    isSending: isWaiting(SignUpAction),
    error: exceptionFor(SignUpAction)?.message,
    account: state.account,
    onName: (text) => dispatch(SetNameAction(text)),
    onEmail: (text) => dispatch(SetEmailAction(text)),
    onPassword: (text) => dispatch(SetPasswordAction(text)),
    onSignUp: () => dispatch(SignUpAction()),
    onStartOver: () => dispatch(StartOverAction()),
  );
}

class _Vm extends Vm {
  _Vm({
    required this.nameError,
    required this.emailError,
    required this.passwordError,
    required this.isSending,
    required this.error,
    required this.account,
    required this.onName,
    required this.onEmail,
    required this.onPassword,
    required this.onSignUp,
    required this.onStartOver,
  }) : super(
         equals: [
           nameError,
           emailError,
           passwordError,
           isSending,
           error,
           account,
         ],
       );

  final String? nameError;
  final String? emailError;
  final String? passwordError;
  final bool isSending;
  final String? error;
  final String? account;
  final ValueChanged<String> onName;
  final ValueChanged<String> onEmail;
  final ValueChanged<String> onPassword;
  final VoidCallback onSignUp;
  final VoidCallback onStartOver;
}

/// The form, or a welcome once the account exists. It knows nothing about
/// the store: the text fields report each change, and show the errors they
/// are given.
class SignUpPage extends StatelessWidget {
  const SignUpPage({
    super.key,
    required this.nameError,
    required this.emailError,
    required this.passwordError,
    required this.isSending,
    required this.error,
    required this.account,
    required this.onName,
    required this.onEmail,
    required this.onPassword,
    required this.onSignUp,
    required this.onStartOver,
  });

  final String? nameError;
  final String? emailError;
  final String? passwordError;
  final bool isSending;
  final String? error;
  final String? account;
  final ValueChanged<String> onName;
  final ValueChanged<String> onEmail;
  final ValueChanged<String> onPassword;
  final VoidCallback onSignUp;
  final VoidCallback onStartOver;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sign up')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: (account == null) ? _form(context) : _welcome(context),
    ),
  );

  Widget _form(BuildContext context) {
    final error = this.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('name'),
          decoration: InputDecoration(labelText: 'Name', errorText: nameError),
          textInputAction: TextInputAction.next,
          onChanged: onName,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('email'),
          decoration: InputDecoration(
            labelText: 'Email',
            errorText: emailError,
          ),
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          onChanged: onEmail,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('password'),
          decoration: InputDecoration(
            labelText: 'Password',
            errorText: passwordError,
          ),
          obscureText: true,
          onChanged: onPassword,
          onSubmitted: (_) => onSignUp(),
        ),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: isSending ? null : onSignUp,
          child: isSending
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Sign up'),
        ),
        if (error != null && !isSending) ...[
          const SizedBox(height: 16),
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _welcome(BuildContext context) => Column(
    children: [
      const SizedBox(height: 48),
      const Icon(Icons.check_circle_outline, size: 64),
      const SizedBox(height: 16),
      Text('Welcome!', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text('Your account is $account.', textAlign: TextAlign.center),
      const SizedBox(height: 32),
      OutlinedButton(onPressed: onStartOver, child: const Text('Start over')),
    ],
  );
}
