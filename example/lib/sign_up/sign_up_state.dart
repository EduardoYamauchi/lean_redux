import 'package:flutter/foundation.dart';

/// What the user typed, and whether the form was sent. The error messages
/// are not stored: they come from the fields, so they can never disagree.
@immutable
class SignUpState {
  const SignUpState({
    this.name = '',
    this.email = '',
    this.password = '',
    this.showErrors = false,
    this.account,
  });

  final String name;
  final String email;
  final String password;

  /// False until the first try to sign up, so a fresh form isn't all red.
  final bool showErrors;

  /// The email of the account that was created, or null before that.
  final String? account;

  String? get nameError => name.trim().isEmpty ? 'Enter your name.' : null;

  String? get emailError =>
      _email.hasMatch(email.trim()) ? null : 'Enter a valid email.';

  String? get passwordError =>
      (password.length >= 8 && password.contains(RegExp(r'\d')))
      ? null
      : 'Use 8 or more characters, with a number.';

  bool get isValid =>
      nameError == null && emailError == null && passwordError == null;

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  SignUpState copy({
    String? name,
    String? email,
    String? password,
    bool? showErrors,
    String? account,
  }) => SignUpState(
    name: name ?? this.name,
    email: email ?? this.email,
    password: password ?? this.password,
    showErrors: showErrors ?? this.showErrors,
    account: account ?? this.account,
  );
}
