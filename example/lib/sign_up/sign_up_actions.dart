import 'package:lean_redux/lean_redux.dart';

import 'sign_up_api.dart';
import 'sign_up_state.dart';

/// Each keystroke dispatches one of these. They are sync, so the field and
/// its error update in the same frame.
class SetNameAction extends ReduxAction<SignUpState> {
  SetNameAction(this.name);

  final String name;

  @override
  SignUpState reduce() => state.copy(name: name);
}

class SetEmailAction extends ReduxAction<SignUpState> {
  SetEmailAction(this.email);

  final String email;

  @override
  SignUpState reduce() => state.copy(email: email);
}

class SetPasswordAction extends ReduxAction<SignUpState> {
  SetPasswordAction(this.password);

  final String password;

  @override
  SignUpState reduce() => state.copy(password: password);
}

/// Turns on the error messages under the fields.
class ShowErrorsAction extends ReduxAction<SignUpState> {
  @override
  SignUpState reduce() => state.copy(showErrors: true);
}

/// Sends the form. `before` stops it when a field is wrong, so the server
/// only sees valid data, and the server can still refuse it.
class SignUpAction extends ReduxAction<SignUpState> {
  SignUpApi get api => env! as SignUpApi;

  @override
  void before() {
    dispatch(ShowErrorsAction());
    if (!state.isValid) {
      throw const UserException('Fix the fields in red first.');
    }
  }

  @override
  Future<SignUpState> reduce() async {
    final email = state.email.trim();
    await api.signUp(name: state.name.trim(), email: email);
    return state.copy(account: email);
  }

  /// The server's refusal is already a message for the user. Anything else
  /// gets a general one.
  @override
  Object? wrapError(Object error, StackTrace stackTrace) => switch (error) {
    UserException() => error,
    EmailTakenException() => const UserException(
      'That email already has an account.',
    ),
    _ => const UserException('Could not sign up. Try again.'),
  };
}

/// Clears the form, to sign up someone else.
class StartOverAction extends ReduxAction<SignUpState> {
  @override
  SignUpState reduce() => const SignUpState();
}
