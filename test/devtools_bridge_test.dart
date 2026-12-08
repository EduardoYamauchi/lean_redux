import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/src/devtools_bridge.dart';

final events = <(String, Map<String, Object?>)>[];
final handlers = <String, developer.ServiceExtensionHandler>{};

List<Map<String, Object?>> eventsOf(String kind) => [
  for (final (k, data) in events)
    if (k == 'lean_redux:$kind') data,
];

Map<String, Object?> call(String method, [Map<String, String>? params]) =>
    DevToolsBridge.handle(method, params ?? const {});

void main() {
  // The bridge registers its service extensions once per isolate, on the first
  // store, so the fakes go in before any store exists.
  DevToolsBridge.post = (kind, data) => events.add((kind, data));
  DevToolsBridge.registerExtension = (method, handler) =>
      handlers[method] = handler;

  setUp(() {
    DevToolsBridge.reset();
    events.clear();
  });

  test('registers the service extensions once', () {
    Store<int>(initialState: 0);
    Store<int>(initialState: 0);
    expect(handlers.keys, {
      'ext.lean_redux.enable',
      'ext.lean_redux.disable',
      'ext.lean_redux.state',
    });
  });

  test('sends nothing until the extension enables it', () async {
    final store = Store<int>(initialState: 0);
    store.dispatch(IncrementAction());
    expect(DevToolsBridge.isOn, isFalse);
    expect(events, isEmpty);

    final result = call('ext.lean_redux.enable');
    expect(DevToolsBridge.isOn, isTrue);
    expect(result['protocol'], DevToolsBridge.protocol);
    expect(result['stores'], [
      {'id': isA<int>(), 'stateType': 'int'},
    ]);

    call('ext.lean_redux.disable');
    store.dispatch(IncrementAction());
    expect(events, isEmpty);
  });

  test('a sync action sends dispatch and end, with the new version', () {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    store.dispatch(IncrementAction());

    final dispatch = eventsOf('dispatch').single;
    expect(dispatch['action'], 'IncrementAction');
    expect(dispatch['text'], 'Action IncrementAction');
    expect(dispatch['seq'], 1);
    expect(dispatch['time'], isA<int>());

    final end = eventsOf('end').single;
    expect(end['seq'], 1);
    expect(end['store'], dispatch['store']);
    expect(end['stateChanged'], isTrue);
    expect(end['version'], 2);
    expect(end.containsKey('state'), isFalse);
    expect(end['dispatchCount'], 1);
    expect(end['reduceCount'], 1);
    expect(end.containsKey('error'), isFalse);
  });

  test('an action that keeps the state keeps the version', () {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    store.dispatch(NothingAction());
    final end = eventsOf('end').single;
    expect(end['stateChanged'], isFalse);
    expect(end['version'], 1);
  });

  test('state with a version returns it and the one before', () {
    final store = Store<int>(initialState: 0);
    final id =
        '${(call('ext.lean_redux.enable')['stores']! as List).single['id']}';
    store.dispatch(IncrementAction());
    store.dispatch(IncrementAction());

    final second = call('ext.lean_redux.state', {
      'storeId': id,
      'version': '2',
    });
    expect(second['kept'], isTrue);
    expect(second['version'], 2);
    expect(second['state'], {'t': 'int', 'v': '1'});
    expect(second['before'], {'t': 'int', 'v': '0'});

    final first = call('ext.lean_redux.state', {'storeId': id, 'version': '1'});
    expect(first['state'], {'t': 'int', 'v': '0'});
    expect(first.containsKey('before'), isFalse);

    final current = call('ext.lean_redux.state', {'storeId': id});
    expect(current['version'], 3);
    expect(current['state'], {'t': 'int', 'v': '2'});
  });

  test('the history keeps the last maxHistory versions', () {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    for (var i = 0; i < DevToolsBridge.maxHistory + 5; i++) {
      store.dispatch(IncrementAction());
    }
    expect(call('ext.lean_redux.state', {'version': '1'}), {
      'protocol': DevToolsBridge.protocol,
      'store': isA<int>(),
      'version': 1,
      'kept': false,
    });
    const last = DevToolsBridge.maxHistory + 6;
    expect(eventsOf('end').last['version'], last);
    expect(call('ext.lean_redux.state', {'version': '$last'})['kept'], isTrue);
    const oldest = last - DevToolsBridge.maxHistory + 1;
    final kept = call('ext.lean_redux.state', {'version': '$oldest'});
    expect(kept['kept'], isTrue);
    expect(kept.containsKey('before'), isFalse);
  });

  test('a state changed while it was off is a new version on enable', () {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    call('ext.lean_redux.disable');
    store.dispatch(IncrementAction());
    expect(call('ext.lean_redux.state')['version'], isNull);
    call('ext.lean_redux.enable');
    expect(call('ext.lean_redux.state')['version'], 2);
  });

  test('a store created while it is on starts its history', () {
    call('ext.lean_redux.enable');
    final store = Store<int>(initialState: 7);
    store.dispatch(IncrementAction());
    expect(eventsOf('end').single['version'], 2);
  });

  test('an async action ends after its await', () async {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    final future = store.dispatchAndWait(SlowAction());
    expect(eventsOf('dispatch'), hasLength(1));
    expect(eventsOf('end'), isEmpty);
    expect(call('ext.lean_redux.state')['actionsInProgress'], ['SlowAction']);

    await future;
    expect(eventsOf('end').single['stateChanged'], isTrue);
    expect(call('ext.lean_redux.state')['state'], {'t': 'int', 'v': '10'});
    expect(call('ext.lean_redux.state')['actionsInProgress'], isEmpty);
  });

  test('a failed action sends its error', () async {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    await store.dispatchAndWait(FailAction());
    final end = eventsOf('end').single;
    expect(end['error'], contains('Name is required'));
    expect(end['userException'], isTrue);
    expect(end.containsKey('swallowed'), isFalse);
  });

  test('an error that wrapError swallows is marked', () async {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    store.dispatch(SwallowAction());
    final end = eventsOf('end').single;
    expect(end['error'], contains('boom'));
    expect(end['swallowed'], isTrue);
    expect(end.containsKey('userException'), isFalse);
  });

  test(
    'an error that wrapError turns into a UserException shows the latter',
    () {
      final store = Store<int>(initialState: 0);
      call('ext.lean_redux.enable');
      store.dispatch(WrapAction());
      final end = eventsOf('end').single;
      expect(end['error'], contains('Try again'));
      expect(end['userException'], isTrue);
      expect(end.containsKey('swallowed'), isFalse);
    },
  );

  test('an action already running when it was enabled still ends', () async {
    final store = Store<int>(initialState: 0);
    final future = store.dispatchAndWait(SlowAction());
    call('ext.lean_redux.enable');
    await future;
    final end = eventsOf('end').single;
    expect(end['seq'], isNull);
    expect(end['stateChanged'], isTrue);
  });

  test('state returns the newest store, or the one asked for', () {
    final first = Store<int>(initialState: 1);
    final second = Store<String>(initialState: 'b');
    final enabled = call('ext.lean_redux.enable');
    final ids = [
      for (final store in enabled['stores']! as List) (store as Map)['id'],
    ];
    expect(ids, hasLength(2));

    final newest = call('ext.lean_redux.state');
    expect(newest['store'], ids.last);
    expect(newest['state'], {'t': 'String', 'v': '"b"'});
    expect(newest['dispatchCount'], 0);
    expect(newest['reduceCount'], 0);
    expect(
      newest['stateTimestamp'],
      second.stateTimestamp.microsecondsSinceEpoch,
    );

    final asked = call('ext.lean_redux.state', {'storeId': '${ids.first}'});
    expect(asked['state'], {'t': 'int', 'v': '1'});
    expect(first.isShutdown, isFalse);

    expect(call('ext.lean_redux.state', {'storeId': '999999'})['store'], null);
  });

  test('stores that shut down leave the list, new stores join it', () {
    final store = Store<int>(initialState: 0);
    call('ext.lean_redux.enable');
    store.shutdown();
    expect(eventsOf('stores').single['stores'], isEmpty);

    Store<bool>(initialState: true);
    expect(eventsOf('stores').last['stores'], [
      {'id': isA<int>(), 'stateType': 'bool'},
    ]);

    expect(DevToolsBridge.isOn, isTrue);
    call('ext.lean_redux.disable');
    store.shutdown();
    expect(eventsOf('stores'), hasLength(2));
  });

  test('an unknown method throws', () {
    expect(() => call('ext.lean_redux.nope'), throwsArgumentError);
  });

  test('the service extensions answer with JSON, and errors', () async {
    Store<int>(initialState: 5);
    final ok = await handlers['ext.lean_redux.enable']!(
      'ext.lean_redux.enable',
      {},
    );
    expect(jsonDecode(ok.result!)['protocol'], DevToolsBridge.protocol);

    final failed = await handlers['ext.lean_redux.state']!(
      'ext.lean_redux.nope',
      {},
    );
    expect(failed.errorCode, developer.ServiceExtensionResponse.extensionError);
    expect(failed.errorDetail, contains('Unknown method'));
  });

  test('an event that cannot be sent does not break the dispatch', () {
    final original = DevToolsBridge.post;
    DevToolsBridge.post = (_, _) => throw StateError('no VM service');
    final printed = <String?>[];
    final originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => printed.add(message);
    try {
      final store = Store<int>(initialState: 0);
      call('ext.lean_redux.enable');
      store.dispatch(IncrementAction());
      expect(store.state, 1);
      expect(printed.first, contains('could not reach DevTools'));
    } finally {
      DevToolsBridge.post = original;
      debugPrint = originalPrint;
    }
  });

  group('describe', () {
    test('primitives, strings, enums and null', () {
      expect(DevToolsBridge.describe(null), {'t': 'Null', 'v': 'null'});
      expect(DevToolsBridge.describe(1.5), {'t': 'double', 'v': '1.5'});
      expect(DevToolsBridge.describe(true), {'t': 'bool', 'v': 'true'});
      expect(DevToolsBridge.describe('a"b'), {'t': 'String', 'v': r'"a\"b"'});
      expect(DevToolsBridge.describe(Color.red), {
        't': 'Color',
        'v': 'Color.red',
      });
    });

    test('lists and maps show their entries', () {
      expect(
        DevToolsBridge.describe({
          'a': [1, 2],
        }),
        {
          't': '_Map<String, List<int>>',
          'v': 'length: 1',
          'c': [
            {
              'n': 'a',
              't': 'List<int>',
              'v': 'length: 2',
              'c': [
                {'n': '[0]', 't': 'int', 'v': '1'},
                {'n': '[1]', 't': 'int', 'v': '2'},
              ],
            },
          ],
        },
      );
    });

    test('a Diagnosticable shows its properties', () {
      final tree = DevToolsBridge.describe(const UserState('Ada', null));
      expect(tree['t'], 'UserState');
      expect(tree['v'], 'UserState');
      expect(tree['c'], [
        {'n': 'name', 't': 'String', 'v': '"Ada"'},
        {'n': 'email', 't': 'Null', 'v': 'none'},
      ]);
    });

    test('a class with toJson shows the map', () {
      final tree = DevToolsBridge.describe(const JsonState(3));
      expect(tree['t'], 'JsonState');
      expect(tree['v'], 'JsonState(3)');
      expect(tree['c'], [
        {'n': 'count', 't': 'int', 'v': '3'},
      ]);
    });

    test('anything else shows its toString and its object id', () {
      DevToolsBridge.objectId = (_) => 'objects/7';
      expect(DevToolsBridge.describe(const PlainState()), {
        't': 'PlainState',
        'v': 'plain',
        'o': 'objects/7',
      });
    });

    test('the default toString is left out', () {
      DevToolsBridge.objectId = (_) => null;
      expect(DevToolsBridge.describe(Opaque()), {'t': 'Opaque', 'v': ''});
    });

    test('an object id that cannot be read is left out', () {
      DevToolsBridge.objectId = (_) => throw UnsupportedError('no VM');
      expect(DevToolsBridge.describe(Opaque()), {'t': 'Opaque', 'v': ''});
    });

    test('a toString that throws does not break it', () {
      expect(DevToolsBridge.describe(BadState())['v'], contains('threw'));
    });

    test('long text is cut', () {
      final tree = DevToolsBridge.describe('x' * 1000);
      expect((tree['v']! as String).length, DevToolsBridge.maxText + 1);
      expect(tree['v'], endsWith('…'));
    });

    test('long lists stop at maxEntries', () {
      final tree = DevToolsBridge.describe(List.filled(250, 0));
      final children = tree['c']! as List;
      expect(children, hasLength(DevToolsBridge.maxEntries + 1));
      expect(children.last, {'t': '…', 'v': '50 more not shown'});
    });

    test('a huge state stops at maxNodes', () {
      final tree = DevToolsBridge.describe([
        for (var i = 0; i < 100; i++) List.filled(100, i),
      ]);
      var nodes = 0;
      void count(Map<String, Object?> node) {
        nodes++;
        for (final child in (node['c'] as List?) ?? const []) {
          count(child as Map<String, Object?>);
        }
      }

      count(tree);
      expect(nodes, lessThan(DevToolsBridge.maxNodes + 200));
      expect(jsonEncode(tree), contains('more not shown'));
    });

    test('deep states stop at maxDepth', () {
      Object value = 0;
      for (var i = 0; i < 30; i++) {
        value = [value];
      }
      var depth = 0;
      Map<String, Object?>? node = DevToolsBridge.describe(value);
      while (node != null) {
        depth++;
        final children = node['c'] as List?;
        node = (children == null || children.isEmpty)
            ? null
            : children.first as Map<String, Object?>;
      }
      expect(depth, DevToolsBridge.maxDepth + 1);
    });
  });
}

enum Color { red }

class IncrementAction extends ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class NothingAction extends ReduxAction<int> {
  @override
  int? reduce() => null;
}

class SlowAction extends ReduxAction<int> {
  @override
  Future<int> reduce() async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return 10;
  }
}

class FailAction extends ReduxAction<int> {
  @override
  Future<int> reduce() async => throw const UserException('Name is required');
}

class SwallowAction extends ReduxAction<int> {
  @override
  int reduce() => throw StateError('boom');

  @override
  Object? wrapError(Object error, StackTrace stackTrace) => null;
}

class WrapAction extends ReduxAction<int> {
  @override
  int reduce() => throw StateError('socket closed');

  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      const UserException('Try again');
}

class UserState with Diagnosticable {
  const UserState(this.name, this.email);

  final String name;
  final String? email;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('name', name, quoted: false));
    properties.add(DiagnosticsProperty<String>('email', email, ifNull: 'none'));
  }
}

class JsonState {
  const JsonState(this.count);

  final int count;

  Map<String, Object?> toJson() => {'count': count};

  @override
  String toString() => 'JsonState($count)';
}

class PlainState {
  const PlainState();

  @override
  String toString() => 'plain';
}

class Opaque {}

class BadState {
  @override
  String toString() => throw StateError('no');
}
