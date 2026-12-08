import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:lean_redux/lean_redux.dart';

/// Tells the lean_redux DevTools extension what the stores do.
///
/// It uses only `dart:developer`: service extensions that the extension calls,
/// and events that it listens to. It never runs in release builds, and it stays
/// silent until the extension calls `ext.lean_redux.enable`, so an app with
/// DevTools closed pays two static checks per action: one when it starts, one
/// when it ends.
///
/// The extension calls:
///
/// - `ext.lean_redux.enable`: starts sending events, returns the stores.
/// - `ext.lean_redux.disable`: stops sending events.
/// - `ext.lean_redux.state`: the state of a store (`storeId`, optional,
///   defaults to the newest store), with its counters and running actions.
///   With a `version`, it returns that version of the state and the one before
///   it, while the store still keeps them (the last [maxHistory]).
///
/// And receives these events, with [eventPrefix] in their kind:
///
/// - `lean_redux:stores`: a store was created or shut down.
/// - `lean_redux:dispatch`: an action started.
/// - `lean_redux:end`: an action finished, with its error, whether it changed
///   the state, and the version of the state after it.
///
/// Events stay small: the state goes to the extension only when it asks for
/// it. A state tree names, for each object it cannot open itself, its VM
/// service object id (`o`), so the extension can read the object's fields.
///
/// Internal to lean_redux: not exported, and not part of its API.
abstract final class DevToolsBridge {
  /// Bumped when the messages change, so the extension can tell.
  static const int protocol = 1;

  /// The prefix of the event kinds the extension listens to.
  static const String eventPrefix = 'lean_redux:';

  static const bool _release = bool.fromEnvironment('dart.vm.product');

  /// The most nodes a state tree has. A bigger state is cut, and the cut node
  /// says how many entries it left out.
  static const int maxNodes = 3000;

  /// How deep a state tree goes.
  static const int maxDepth = 12;

  /// The most entries shown of one list or map.
  static const int maxEntries = 200;

  /// The longest text of an action, error or value.
  static const int maxText = 500;

  /// How many versions of its state each store keeps while the extension is
  /// on, so the extension can show the state after any recent action.
  static const int maxHistory = 200;

  /// The `#1a2b3` that `toStringShort` adds, which changes on every run.
  static final RegExp _hash = RegExp(r'#[0-9a-f]{5}$');

  static bool _enabled = false;
  static bool _registered = false;
  static int _nextStoreId = 0;
  static int _nextSeq = 0;
  static final List<WeakReference<Store>> _stores = [];
  static final Expando<int> _storeIds = Expando();
  static final Expando<int> _running = Expando();
  static final Expando<_History> _history = Expando();

  /// Sends an event to DevTools. Tests replace it to read the events.
  @visibleForTesting
  static void Function(String kind, Map<String, Object?> data) post =
      developer.postEvent;

  /// Registers a service extension. Tests replace it.
  @visibleForTesting
  static void Function(String method, developer.ServiceExtensionHandler handler)
  registerExtension = developer.registerExtension;

  /// The VM service id of an object, or null without a VM service. Tests
  /// replace it.
  @visibleForTesting
  static String? Function(Object object) objectId =
      developer.Service.getObjectId;

  /// Whether events are being sent. The store checks it before each call.
  static bool get isOn => !_release && _enabled;

  /// Forgets the stores and turns events off. For tests.
  @visibleForTesting
  static void reset() {
    _enabled = false;
    _stores.clear();
    _nextSeq = 0;
    objectId = developer.Service.getObjectId;
  }

  /// Called by every new store.
  static void addStore(Store store) {
    if (_release) return;
    _stores.removeWhere((ref) {
      final other = ref.target;
      return other == null || other.isShutdown;
    });
    _storeIds[store] = ++_nextStoreId;
    _stores.add(WeakReference(store));
    _register();
    if (_enabled) {
      _record(store);
      _send('stores', {'stores': _storeList()});
    }
  }

  /// Called when a store shuts down.
  static void removeStore(Store store) {
    if (!isOn) return;
    _send('stores', {'stores': _storeList()});
  }

  /// Called when [action] starts, after its dispatch was accepted.
  static void onDispatch(Store store, ReduxAction action) {
    final seq = ++_nextSeq;
    _running[action] = seq;
    _send('dispatch', {
      'store': _storeIds[store],
      'seq': seq,
      'action': _actionName(action),
      'text': _text(action),
      'time': DateTime.now().microsecondsSinceEpoch,
    });
  }

  /// Called when [action] finishes. Its error comes from its status: the one
  /// after `wrapError`, or the original one when `wrapError` swallowed it.
  static void onEnd(Store store, ReduxAction action) {
    final seq = _running[action];
    _running[action] = null;
    final history = _history[store];
    final versions = history?.versions.length;
    final version = _record(store);
    final changed = history?.versions.length != versions;
    final original = action.status.originalError;
    final wrapped = action.status.wrappedError;
    final error = wrapped ?? original;
    _send('end', {
      'store': _storeIds[store],
      'seq': seq,
      'action': _actionName(action),
      'time': DateTime.now().microsecondsSinceEpoch,
      if (error != null) 'error': _text(error),
      if (error is UserException) 'userException': true,
      if (original != null && wrapped == null) 'swallowed': true,
      'stateChanged': changed,
      'version': version,
      'dispatchCount': store.dispatchCount,
      'reduceCount': store.reduceCount,
    });
  }

  /// Handles a call from the extension. The registered service extensions call
  /// it, and tests call it directly.
  @visibleForTesting
  static Map<String, Object?> handle(
    String method,
    Map<String, String> parameters,
  ) {
    switch (method) {
      case 'ext.lean_redux.enable':
        _enabled = true;
        for (final ref in _stores) {
          if (ref.target case final store?) _record(store);
        }
        return {'protocol': protocol, 'stores': _storeList()};
      case 'ext.lean_redux.disable':
        _enabled = false;
        return {'protocol': protocol};
      case 'ext.lean_redux.state':
        final store = _store(int.tryParse(parameters['storeId'] ?? ''));
        if (store == null) return {'protocol': protocol, 'store': null};
        final asked = int.tryParse(parameters['version'] ?? '');
        if (asked != null) return _version(store, asked);
        return {
          'protocol': protocol,
          'store': _storeIds[store],
          'version': _isOnRecord(store) ? _history[store]!.last : null,
          'state': describe(store.state),
          'dispatchCount': store.dispatchCount,
          'reduceCount': store.reduceCount,
          'stateTimestamp': store.stateTimestamp.microsecondsSinceEpoch,
          'actionsInProgress': [
            for (final action in store.actionsInProgress()) _actionName(action),
          ],
        };
      default:
        throw ArgumentError.value(method, 'method', 'Unknown method');
    }
  }

  /// Turns [value] into a tree the extension can show.
  ///
  /// Each node is a map with the type (`t`), an optional name (`n`), a short
  /// description (`v`) and the children (`c`). Children come from, in order:
  /// the properties of a [Diagnosticable], the entries of a [Map] or an
  /// [Iterable], or the map returned by a `toJson()` method. Anything else
  /// shows its `toString()`, unless it is the default one, and its VM service
  /// object id (`o`), which the extension uses to read its fields.
  @visibleForTesting
  static Map<String, Object?> describe(Object? value) =>
      _node(null, value, 0, _Budget(maxNodes));

  /// Adds the current state of [store] to its history when it is new, and
  /// returns its version.
  static int _record(Store store) {
    final history = _history[store] ??= _History();
    final state = store.state;
    if (history.versions.isEmpty ||
        !identical(history.versions.last.$2, state)) {
      history.versions.add((++history.last, state));
      if (history.versions.length > maxHistory) history.versions.removeAt(0);
    }
    return history.last;
  }

  static bool _isOnRecord(Store store) {
    final versions = _history[store]?.versions;
    return versions != null &&
        versions.isNotEmpty &&
        identical(versions.last.$2, store.state);
  }

  static Map<String, Object?> _version(Store store, int version) {
    final versions = _history[store]?.versions ?? const [];
    final index = versions.indexWhere((entry) => entry.$1 == version);
    return {
      'protocol': protocol,
      'store': _storeIds[store],
      'version': version,
      'kept': index >= 0,
      if (index >= 0) 'state': describe(versions[index].$2),
      if (index > 0) 'before': describe(versions[index - 1].$2),
    };
  }

  static void _register() {
    if (_registered) return;
    _registered = true;
    for (final method in const [
      'ext.lean_redux.enable',
      'ext.lean_redux.disable',
      'ext.lean_redux.state',
    ]) {
      registerExtension(method, (method, parameters) async {
        try {
          return developer.ServiceExtensionResponse.result(
            jsonEncode(handle(method, parameters)),
          );
        } catch (error) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.extensionError,
            _text(error),
          );
        }
      });
    }
  }

  static void _send(String kind, Map<String, Object?> data) {
    try {
      post('$eventPrefix$kind', data);
    } catch (error) {
      // DevTools must never break the app.
      debugPrint('lean_redux could not reach DevTools: ${_text(error)}');
    }
  }

  static List<Map<String, Object?>> _storeList() => [
    for (final ref in _stores)
      if (ref.target case final store? when !store.isShutdown)
        {
          'id': _storeIds[store],
          'stateType': store.state.runtimeType.toString(),
        },
  ];

  static Store? _store(int? id) {
    Store? found;
    for (final ref in _stores) {
      final store = ref.target;
      if (store == null || store.isShutdown) continue;
      if (id == null || _storeIds[store] == id) found = store;
    }
    return found;
  }

  static String _actionName(ReduxAction action) {
    final name = action.runtimeType.toString();
    final generic = name.indexOf('<');
    return generic < 0 ? name : name.substring(0, generic);
  }

  static String _text(Object? value) {
    String text;
    try {
      text = value.toString();
    } catch (error) {
      text = 'toString() threw ${error.runtimeType}';
    }
    return text.length <= maxText ? text : '${text.substring(0, maxText)}…';
  }

  static Map<String, Object?> _node(
    String? name,
    Object? value,
    int depth,
    _Budget budget,
  ) {
    budget.left--;
    final node = <String, Object?>{
      'n': ?name,
      't': value == null ? 'Null' : value.runtimeType.toString(),
    };
    if (value == null || value is num || value is bool || value is Enum) {
      node['v'] = _text(value);
      return node;
    }
    if (value is String) {
      node['v'] = _text(jsonEncode(value));
      return node;
    }

    final open = depth < maxDepth && budget.left > 0;
    if (value is Diagnosticable) {
      node['v'] = _text(value.toStringShort().replaceFirst(_hash, ''));
      if (open) {
        node['c'] = [
          for (final property in value.toDiagnosticsNode().getProperties())
            if (budget.left > 0)
              property.value == null
                  ? {
                      'n': property.name,
                      't': 'Null',
                      'v': _text(property.toDescription()),
                    }
                  : _node(property.name, property.value, depth + 1, budget),
        ];
      }
      return node;
    }
    if (value is Map) {
      node['v'] = 'length: ${value.length}';
      if (open) {
        node['c'] = _entries(value.entries, depth, budget, value.length);
      }
      return node;
    }
    if (value is Iterable) {
      final length = value.length;
      node['v'] = 'length: $length';
      if (open) {
        var index = 0;
        node['c'] = _entries(
          value.map((item) => MapEntry('[${index++}]', item)),
          depth,
          budget,
          length,
        );
      }
      return node;
    }

    final text = _text(value);
    final json = _toJson(value);
    if (json is Map && open) {
      node['v'] = text;
      node['c'] = _entries(json.entries, depth, budget, json.length);
      return node;
    }
    // The default toString says nothing the type does not.
    node['v'] = text.startsWith("Instance of '") ? '' : text;
    if (_objectId(value) case final id?) node['o'] = id;
    return node;
  }

  static List<Map<String, Object?>> _entries(
    Iterable<MapEntry<Object?, Object?>> entries,
    int depth,
    _Budget budget,
    int length,
  ) {
    final children = <Map<String, Object?>>[];
    for (final entry in entries) {
      if (children.length >= maxEntries || budget.left <= 0) {
        children.add({
          't': '…',
          'v': '${length - children.length} more not shown',
        });
        break;
      }
      children.add(_node(_text(entry.key), entry.value, depth + 1, budget));
    }
    return children;
  }

  static String? _objectId(Object value) {
    try {
      return objectId(value);
    } catch (_) {
      return null;
    }
  }

  /// The result of `value.toJson()`, or null when it has none or it throws.
  static Object? _toJson(Object value) {
    try {
      // ignore: avoid_dynamic_calls
      return (value as dynamic).toJson();
    } catch (_) {
      return null;
    }
  }
}

/// The recent versions of the state of one store, oldest first.
class _History {
  /// The newest version number.
  int last = 0;

  final List<(int version, Object? state)> versions = [];
}

class _Budget {
  _Budget(this.left);

  int left;
}
