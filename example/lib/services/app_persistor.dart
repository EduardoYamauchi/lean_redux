import 'package:lean_redux/lean_redux.dart';

import '../state/app_state.dart';
import 'json_file.dart';

/// Saves the tasks and the filter while the app runs, and reads them back at
/// startup. The store calls it after the state changes, at most once every
/// 2 seconds.
class AppPersistor extends Persistor<AppState> {
  AppPersistor(this._file);

  final JsonFile _file;

  @override
  Future<AppState?> readState() async {
    final json = await _file.load();
    if (json == null) return null;
    return AppState.fromJson((json as Map).cast<String, Object?>());
  }

  @override
  Future<void> persistDifference({
    required AppState? lastPersistedState,
    required AppState newState,
  }) async {
    // Typing in the search field or flipping a demo switch saves nothing.
    if (lastPersistedState != null &&
        lastPersistedState.todos == newState.todos &&
        lastPersistedState.filter == newState.filter) {
      return;
    }
    await _file.save(newState.toJson());
  }

  @override
  Future<void> deleteState() => _file.delete();
}
