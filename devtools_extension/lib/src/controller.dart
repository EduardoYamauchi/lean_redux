import 'dart:async';

import 'package:flutter/foundation.dart';

import 'connection.dart';
import 'model.dart';

/// Keeps what the extension shows, from the events of the app.
class LeanReduxController extends ChangeNotifier {
  LeanReduxController(this.connection, {this.maxRecords = 5000}) {
    _events = connection.events.listen(_onEvent);
    connection.available.addListener(_onAvailable);
    _onAvailable();
  }

  final Connection connection;

  /// The most actions kept. The oldest go first.
  final int maxRecords;

  late final StreamSubscription<(String, Map<String, Object?>)> _events;

  /// The actions, oldest first.
  List<ActionRecord> get records => List.unmodifiable(_records);
  final List<ActionRecord> _records = [];
  final Map<int, ActionRecord> _running = {};

  /// The stores the app has, as `id` to state type.
  Map<int, String> get stores => Map.unmodifiable(_stores);
  final Map<int, String> _stores = {};

  /// The store being shown. Null shows the newest.
  int? get storeId => _storeId ?? (_stores.isEmpty ? null : _stores.keys.last);
  int? _storeId;

  /// The selected action, or null to show the current state.
  ActionRecord? get selected => _selected;
  ActionRecord? _selected;

  String get filter => _filter;
  String _filter = '';

  /// The state from the last `ext.lean_redux.state` call.
  StateNode? get currentState => _currentState;
  StateNode? _currentState;

  int dispatchCount = 0;
  int reduceCount = 0;

  /// Whether the app is connected and sending events.
  bool get enabled => _enabled;
  bool _enabled = false;

  /// What went wrong talking to the app, if anything.
  String? get problem => _problem ?? _protocolProblem;
  String? _problem;

  /// Set when the app speaks a newer protocol than this extension.
  String? _protocolProblem;

  bool _refreshing = false;
  bool _refreshAgain = false;
  final Set<ActionRecord> _loading = {};

  /// The actions of the shown store that match the filter, newest first.
  List<ActionRecord> get visibleRecords {
    final query = _filter.trim().toLowerCase();
    return [
      for (final record in _records.reversed)
        if ((record.store == null || record.store == storeId) &&
            (query.isEmpty ||
                record.action.toLowerCase().contains(query) ||
                record.text.toLowerCase().contains(query)))
          record,
    ];
  }

  int get runningCount => _records
      .where(
        (r) =>
            r.status == ActionStatus.running &&
            (r.store == null || r.store == storeId),
      )
      .length;

  int get failedCount => _records
      .where(
        (r) =>
            r.status == ActionStatus.failed &&
            (r.store == null || r.store == storeId),
      )
      .length;

  /// Shows [record], reading its state from the app the first time.
  void select(ActionRecord? record) {
    _selected = record;
    notifyListeners();
    if (record != null) unawaited(_load(record));
  }

  void setFilter(String value) {
    _filter = value;
    notifyListeners();
  }

  void selectStore(int id) {
    _storeId = id;
    _selected = null;
    notifyListeners();
    unawaited(refreshState());
  }

  /// Forgets the recorded actions.
  void clear() {
    _records.clear();
    _running.clear();
    _selected = null;
    notifyListeners();
  }

  /// Asks the app for the current state of the shown store. A call made while
  /// one is running asks again when it ends.
  Future<void> refreshState() async {
    if (!connection.available.value) return;
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        final answer = await connection.call('state', {
          if (storeId != null) 'storeId': '$storeId',
        });
        _currentState = await _read(answer['state']);
        dispatchCount = (answer['dispatchCount'] as int?) ?? dispatchCount;
        reduceCount = (answer['reduceCount'] as int?) ?? reduceCount;
        _problem = null;
        notifyListeners();
      } while (_refreshAgain);
    } catch (error) {
      _problem = 'Could not read the state: $error';
      notifyListeners();
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _load(ActionRecord record) async {
    if (record.state != null ||
        record.version == null ||
        !record.kept ||
        !connection.available.value ||
        !_loading.add(record)) {
      return;
    }
    try {
      final answer = await connection.call('state', {
        if (record.store != null) 'storeId': '${record.store}',
        'version': '${record.version}',
      });
      if (answer['kept'] == true) {
        final (state, before) = await (
          _read(answer['state']),
          record.stateChanged ? _read(answer['before']) : Future.value(),
        ).wait;
        record
          ..state = state
          ..stateBefore = before;
      } else {
        record.kept = false;
      }
      _problem = null;
    } catch (error) {
      _problem = 'Could not read the state: $error';
    } finally {
      _loading.remove(record);
    }
    notifyListeners();
  }

  /// Reads a state tree the bridge sent, and the objects it could not open.
  Future<StateNode?> _read(Object? json) async {
    if (json is! Map) return null;
    final node = StateNode.fromJson(json.cast<String, Object?>());
    await readObjects(node, connection.readObject);
    return node;
  }

  Future<void> _onAvailable() async {
    if (!connection.available.value) {
      // The app restarted, or is not there yet: its stores are gone.
      _enabled = false;
      _stores.clear();
      _storeId = null;
      _currentState = null;
      _running.clear();
      // The versions of the old run are gone with it.
      for (final record in _records) {
        if (record.state == null) record.kept = false;
        record.version = null;
      }
      notifyListeners();
      return;
    }
    try {
      final answer = await connection.call('enable');
      final protocol = answer['protocol'];
      _protocolProblem = (protocol is int && protocol > supportedProtocol)
          ? 'The app uses a newer lean_redux. Update this extension to see '
                'everything.'
          : null;
      _problem = null;
      _setStores(answer['stores']);
      _enabled = true;
    } catch (error) {
      _problem = 'Could not connect to lean_redux: $error';
      notifyListeners();
      return;
    }
    notifyListeners();
    await refreshState();
  }

  void _setStores(Object? list) {
    _stores.clear();
    for (final store in (list as List?) ?? const []) {
      final map = (store as Map).cast<String, Object?>();
      _stores[map['id']! as int] = map['stateType'] as String? ?? '';
    }
    if (_storeId != null && !_stores.containsKey(_storeId)) _storeId = null;
  }

  void _onEvent((String, Map<String, Object?>) event) {
    final (kind, data) = event;
    switch (kind) {
      case 'stores':
        _setStores(data['stores']);
      case 'dispatch':
        _onDispatch(data);
      case 'end':
        _onEnd(data);
      default:
        return;
    }
    notifyListeners();
  }

  void _onDispatch(Map<String, Object?> data) {
    final record = ActionRecord(
      seq: data['seq'] as int?,
      store: data['store'] as int?,
      action: data['action'] as String? ?? '?',
      text: data['text'] as String? ?? '',
      started: _time(data['time']),
    );
    _records.add(record);
    if (record.seq != null) _running[record.seq!] = record;
    while (_records.length > maxRecords) {
      final removed = _records.removeAt(0);
      _running.remove(removed.seq);
      if (identical(removed, _selected)) _selected = null;
    }
  }

  void _onEnd(Map<String, Object?> data) {
    final seq = data['seq'] as int?;
    var record = seq == null ? null : _running.remove(seq);
    if (record == null) {
      // It started before the extension connected.
      record = ActionRecord(
        seq: seq,
        store: data['store'] as int?,
        action: data['action'] as String? ?? '?',
        text: data['action'] as String? ?? '',
        started: null,
      );
      _records.add(record);
    }
    record
      ..ended = _time(data['time'])
      ..error = data['error'] as String?
      ..userException = data['userException'] == true
      ..swallowed = data['swallowed'] == true
      ..stateChanged = data['stateChanged'] == true;

    record.version = data['version'] as int?;
    if (record.stateChanged && _selected == null && record.store == storeId) {
      unawaited(refreshState());
    }
    dispatchCount = (data['dispatchCount'] as int?) ?? dispatchCount;
    reduceCount = (data['reduceCount'] as int?) ?? reduceCount;
  }

  static DateTime? _time(Object? micros) =>
      micros is int ? DateTime.fromMicrosecondsSinceEpoch(micros) : null;

  @override
  void dispose() {
    unawaited(_events.cancel());
    connection.available.removeListener(_onAvailable);
    super.dispose();
  }
}
