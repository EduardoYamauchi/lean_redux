import 'package:lean_redux/lean_redux.dart';

import '../state/app_state.dart';
import 'app_action.dart';

/// Shows all tasks, only the active ones, or only the done ones.
class SetFilterAction extends AppAction {
  SetFilterAction(this.filter);

  final Filter filter;

  @override
  AppState reduce() => state.copy(filter: filter);
}

/// Filters the list by text.
///
/// [Debounce] waits until typing stops for 300 ms, so the list does not
/// rebuild on every key.
class SearchAction extends AppAction with Debounce {
  SearchAction(this.text);

  final String text;

  @override
  int get debounce => 300;

  @override
  Future<AppState> reduce() async => state.copy(search: text.trim());
}

/// Pretends the device is offline. `main` passes this switch to the store's
/// internet check, so actions with [CheckInternet] see it.
class SetOfflineAction extends AppAction {
  SetOfflineAction(this.offline);

  final bool offline;

  @override
  AppState reduce() => state.copy(demo: state.demo.copy(offline: offline));
}

/// Makes the fake server fail every request. An action may have side effects
/// like this one, as long as the state changes only through what it returns.
class SetServerFailsAction extends AppAction {
  SetServerFailsAction(this.fails);

  final bool fails;

  @override
  AppState reduce() {
    api.failing = fails;
    return state.copy(demo: state.demo.copy(serverFails: fails));
  }
}
