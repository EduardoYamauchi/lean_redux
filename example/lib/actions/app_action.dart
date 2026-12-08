import 'package:lean_redux/lean_redux.dart';

import '../services/todo_api.dart';
import '../state/app_state.dart';

/// The base of every action in the app. It gives them typed access to the
/// services the store was created with.
abstract class AppAction extends ReduxAction<AppState> {
  TodoApi get api => (env! as Services).api;
}

/// Turns server errors from any action into a message for the user. Actions
/// that want their own message override `wrapError`, which runs first.
class AppWrapError extends GlobalWrapError<AppState> {
  @override
  Object? wrap(
    Object error,
    StackTrace stackTrace,
    ReduxAction<AppState> action,
  ) => error is ApiException ? UserException(error.message) : error;
}
