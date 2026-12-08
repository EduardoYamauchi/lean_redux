import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux_devtools/src/controller.dart';
import 'package:lean_redux_devtools/src/model.dart';

import 'fake_connection.dart';

Future<(FakeConnection, LeanReduxController)> connected() async {
  final connection = FakeConnection();
  final controller = LeanReduxController(connection);
  connection.available.value = true;
  await pumpEventQueue();
  return (connection, controller);
}

void main() {
  test(
    'waits for the app, then enables the bridge and reads the state',
    () async {
      final connection = FakeConnection();
      final controller = LeanReduxController(connection);
      await pumpEventQueue();
      expect(connection.calls, isEmpty);
      expect(controller.enabled, isFalse);

      connection.available.value = true;
      await pumpEventQueue();
      expect(connection.calls.map((c) => c.$1), ['enable', 'state']);
      expect(connection.calls.last.$2, {'storeId': '1'});
      expect(controller.enabled, isTrue);
      expect(controller.stores, {1: 'AppState'});
      expect(controller.currentState!.value, '0');
      expect(controller.dispatchCount, 4);
      expect(controller.reduceCount, 3);
    },
  );

  test('a restart of the app forgets its stores and enables again', () async {
    final (connection, controller) = await connected();
    connection.available.value = false;
    await pumpEventQueue();
    expect(controller.enabled, isFalse);
    expect(controller.stores, isEmpty);
    expect(controller.currentState, isNull);

    connection.available.value = true;
    await pumpEventQueue();
    expect(controller.enabled, isTrue);
    expect(connection.calls.where((c) => c.$1 == 'enable'), hasLength(2));
  });

  test('records actions from dispatch to end', () async {
    final (connection, controller) = await connected();
    connection.send('dispatch', dispatchEvent(1, 'IncrementAction'));
    final record = controller.records.single;
    expect(record.status, ActionStatus.running);
    expect(controller.runningCount, 1);

    connection.state = counterState(1);
    connection.send(
      'end',
      endEvent(1, 'IncrementAction', version: 2, changed: true),
    );
    expect(record.status, ActionStatus.done);
    expect(record.duration, const Duration(microseconds: 2500));
    expect(record.stateChanged, isTrue);
    expect(record.version, 2);
    expect(record.state, isNull);
    expect(controller.dispatchCount, 1);
    expect(controller.runningCount, 0);

    // The current state follows the app.
    await pumpEventQueue();
    expect(controller.currentState!.children.first.value, '1');
  });

  test('reads the state of an action when it is selected', () async {
    final (connection, controller) = await connected();
    connection.versions = {1: counterState(0), 2: counterState(1)};
    connection
      ..send('dispatch', dispatchEvent(1, 'IncrementAction'))
      ..send('end', endEvent(1, 'IncrementAction', version: 2, changed: true));
    final record = controller.records.single;
    controller.select(record);
    expect(controller.selected, same(record));
    await pumpEventQueue();
    expect(connection.calls.last.$1, 'state');
    expect(connection.calls.last.$2, {'storeId': '1', 'version': '2'});
    expect(record.state!.children.first.value, '1');
    expect(record.stateBefore!.children.first.value, '0');

    // It reads it once.
    final calls = connection.calls.length;
    controller.select(null);
    controller.select(record);
    await pumpEventQueue();
    expect(connection.calls, hasLength(calls));
  });

  test('an action that keeps the state reads no state before', () async {
    final (connection, controller) = await connected();
    connection.versions = {1: counterState(0), 2: counterState(1)};
    connection.send('end', endEvent(5, 'NothingAction', version: 2));
    final record = controller.records.single;
    controller.select(record);
    await pumpEventQueue();
    expect(record.stateChanged, isFalse);
    expect(record.state, isNotNull);
    expect(record.stateBefore, isNull);
  });

  test('a state the app no longer has is marked', () async {
    final (connection, controller) = await connected();
    connection.send('end', endEvent(5, 'OldAction', version: 9, changed: true));
    final record = controller.records.single;
    controller.select(record);
    await pumpEventQueue();
    expect(record.kept, isFalse);
    expect(record.state, isNull);
  });

  test('a running action is not read', () async {
    final (connection, controller) = await connected();
    connection.send('dispatch', dispatchEvent(1, 'SlowAction'));
    final calls = connection.calls.length;
    controller.select(controller.records.single);
    await pumpEventQueue();
    expect(connection.calls, hasLength(calls));
  });

  test('a failed read shows a problem', () async {
    final (connection, controller) = await connected();
    connection.send('end', endEvent(5, 'AAction', version: 2));
    connection.failWith = Exception('gone');
    controller.select(controller.records.single);
    await pumpEventQueue();
    expect(controller.problem, contains('Could not read the state'));
    expect(controller.records.single.kept, isTrue);
  });

  test('a restart makes the old states unreadable', () async {
    final (connection, controller) = await connected();
    connection.versions = {1: counterState(0), 2: counterState(1)};
    connection
      ..send('end', endEvent(1, 'AAction', version: 2, changed: true))
      ..send('end', endEvent(2, 'BAction', version: 2));
    final [read, unread] = controller.records;
    controller.select(read);
    await pumpEventQueue();
    connection.available.value = false;
    await pumpEventQueue();
    expect(read.kept, isTrue);
    expect(read.state, isNotNull);
    expect(unread.kept, isFalse);
    expect(unread.version, isNull);
  });

  test('refreshes the current state once more when asked while busy', () async {
    final (connection, controller) = await connected();
    final calls = connection.calls.length;
    connection
      ..send('end', endEvent(1, 'AAction', version: 2, changed: true))
      ..send('end', endEvent(2, 'BAction', version: 3, changed: true))
      ..send('end', endEvent(3, 'CAction', version: 4, changed: true));
    await pumpEventQueue();
    expect(connection.calls.length - calls, 2);
  });

  test('reads the objects the bridge could not open', () async {
    final (connection, controller) = await connected();
    connection
      ..state = {'t': 'AppState', 'v': '', 'o': 'objects/1'}
      ..objects = {
        'objects/1': {
          't': 'AppState',
          'v': '',
          'c': [
            {'n': 'counter', 't': 'int', 'v': '3'},
            {'n': 'user', 't': 'User', 'v': '', 'o': 'objects/2'},
          ],
        },
        'objects/2': {
          't': 'User',
          'v': '',
          'c': [
            {'n': 'name', 't': 'String', 'v': '"Ada"'},
          ],
        },
      };
    await controller.refreshState();
    final state = controller.currentState!;
    expect(state.objectId, isNull);
    expect(state.children.map((c) => c.name), ['counter', 'user']);
    expect(state.children.last.children.single.value, '"Ada"');
  });

  test('failures, UserExceptions and swallowed errors', () async {
    final (connection, controller) = await connected();
    connection
      ..send('dispatch', dispatchEvent(1, 'SaveAction'))
      ..send(
        'end',
        endEvent(
          1,
          'SaveAction',
          error: 'Name is required',
          userException: true,
        ),
      )
      ..send('dispatch', dispatchEvent(2, 'PingAction'))
      ..send('end', endEvent(2, 'PingAction', error: 'boom', swallowed: true));
    final [failed, swallowed] = controller.records;
    expect(failed.status, ActionStatus.failed);
    expect(failed.userException, isTrue);
    expect(swallowed.status, ActionStatus.done);
    expect(swallowed.swallowed, isTrue);
    expect(controller.failedCount, 1);
  });

  test('an end without its dispatch adds the action', () async {
    final (connection, controller) = await connected();
    connection.send(
      'end',
      endEvent(null, 'EarlyAction', version: 2, changed: true),
    );
    final record = controller.records.single;
    expect(record.action, 'EarlyAction');
    expect(record.started, isNull);
    expect(record.duration, isNull);
    expect(record.status, ActionStatus.done);
  });

  test('filters by name and text, newest first', () async {
    final (connection, controller) = await connected();
    connection
      ..send('dispatch', dispatchEvent(1, 'IncrementAction'))
      ..send('dispatch', dispatchEvent(2, 'LoadUserAction'))
      ..send('dispatch', dispatchEvent(3, 'IncrementAction'));
    expect(controller.visibleRecords.map((r) => r.seq), [3, 2, 1]);
    controller.setFilter('increment');
    expect(controller.filter, 'increment');
    expect(controller.visibleRecords.map((r) => r.seq), [3, 1]);
    controller.setFilter('action loaduser');
    expect(controller.visibleRecords.map((r) => r.seq), [2]);
  });

  test('shows the actions of the chosen store', () async {
    final (connection, controller) = await connected();
    connection
      ..send('stores', {
        'stores': [
          {'id': 1, 'stateType': 'AppState'},
          {'id': 2, 'stateType': 'int'},
        ],
      })
      ..send('dispatch', dispatchEvent(1, 'AAction'))
      ..send('dispatch', dispatchEvent(2, 'BAction', store: 2));
    expect(controller.storeId, 2);
    expect(controller.visibleRecords.map((r) => r.action), ['BAction']);

    controller.selectStore(1);
    await pumpEventQueue();
    expect(controller.visibleRecords.map((r) => r.action), ['AAction']);
    expect(connection.calls.last.$2, {'storeId': '1'});

    connection.send('stores', {
      'stores': [
        {'id': 2, 'stateType': 'int'},
      ],
    });
    expect(controller.storeId, 2);
  });

  test('keeps at most maxRecords actions', () async {
    final connection = FakeConnection();
    final controller = LeanReduxController(connection, maxRecords: 2);
    connection.available.value = true;
    await pumpEventQueue();
    for (var seq = 1; seq <= 3; seq++) {
      connection.send('dispatch', dispatchEvent(seq, 'A${seq}Action'));
    }
    controller.select(controller.records.first);
    connection.send('dispatch', dispatchEvent(4, 'A4Action'));
    expect(controller.records.map((r) => r.seq), [3, 4]);
    expect(controller.selected, isNull);
  });

  test('clear forgets the actions', () async {
    final (connection, controller) = await connected();
    connection.send('dispatch', dispatchEvent(1, 'IncrementAction'));
    controller.select(controller.records.single);
    controller.clear();
    expect(controller.records, isEmpty);
    expect(controller.selected, isNull);
  });

  test('ignores unknown events', () async {
    final (connection, controller) = await connected();
    connection.send('later', {});
    expect(controller.records, isEmpty);
  });

  test('reports a newer protocol and failed calls', () async {
    final connection = FakeConnection()..protocol = 2;
    final controller = LeanReduxController(connection);
    connection.available.value = true;
    await pumpEventQueue();
    expect(controller.problem, contains('newer lean_redux'));

    connection.failWith = Exception('gone');
    await controller.refreshState();
    expect(controller.problem, contains('Could not read the state'));

    connection.available.value = false;
    await pumpEventQueue();
    connection.available.value = true;
    await pumpEventQueue();
    expect(controller.problem, contains('Could not connect'));
    controller.dispose();
  });

  test('refreshState does nothing without the app', () async {
    final connection = FakeConnection();
    final controller = LeanReduxController(connection);
    await controller.refreshState();
    expect(connection.calls, isEmpty);
  });

  group('readObjects', () {
    StateNode opaque(String id, [String name = 'x']) =>
        StateNode(name: name, type: 'T', value: '', children: [], objectId: id);

    test('stops at maxDepth', () async {
      final reads = <String>[];
      final root = opaque('0');
      await readObjects(root, (id) async {
        reads.add(id);
        return StateNode(
          name: null,
          type: 'T',
          value: 'T',
          children: [opaque('${int.parse(id) + 1}')],
        );
      }, maxDepth: 3);
      expect(reads, ['0', '1', '2']);
      expect(root.value, 'T');
    });

    test('stops at maxNodes and says how many it left out', () async {
      final root = opaque('0');
      await readObjects(
        root,
        (id) async => StateNode(
          name: null,
          type: 'List',
          value: 'length: 10',
          children: [for (var i = 0; i < 10; i++) opaque('$i', '[$i]')],
        ),
        maxNodes: 5,
      );
      expect(root.children, hasLength(5));
      expect(root.children.last.value, '6 more not shown');
      expect(root.value, 'length: 10');
    });

    test('a node that cannot be read stays as it is', () async {
      final root = StateNode(
        name: null,
        type: 'AppState',
        value: '',
        children: [opaque('1'), opaque('2')],
      );
      await readObjects(
        root,
        (id) async => id == '1' ? null : throw StateError('expired'),
      );
      expect(root.children.map((c) => c.objectId), ['1', '2']);
    });
  });

  group('changedPaths', () {
    StateNode node(Map<String, Object?> json) => StateNode.fromJson(json);

    test('marks changed leaves and their ancestors', () {
      expect(changedPaths(node(counterState(1)), node(counterState(2))), {
        '',
        '/counter',
      });
      expect(
        changedPaths(node(counterState(1)), node(counterState(1))),
        isEmpty,
      );
    });

    test('everything is new without a state before', () {
      expect(changedPaths(null, node(counterState(1))), {
        '',
        '/counter',
        '/name',
      });
    });

    test('a removed entry changes its parent', () {
      final before = node({
        't': 'List<int>',
        'v': 'length: 2',
        'c': [
          {'n': '[0]', 't': 'int', 'v': '1'},
          {'n': '[1]', 't': 'int', 'v': '2'},
        ],
      });
      final after = node({
        't': 'List<int>',
        'v': 'length: 2',
        'c': [
          {'n': '[0]', 't': 'int', 'v': '1'},
        ],
      });
      expect(changedPaths(before, after), {''});
    });

    test('unnamed children use their index', () {
      final tree = node({
        't': 'List',
        'v': '',
        'c': [
          {'t': '…', 'v': '3 more not shown'},
        ],
      });
      expect(changedPaths(null, tree), {'', '/#0'});
    });
  });

  test('formats durations and times', () {
    expect(formatDuration(null), '');
    expect(formatDuration(const Duration(microseconds: 420)), '0.42 ms');
    expect(formatDuration(const Duration(microseconds: 12300)), '12.3 ms');
    expect(formatDuration(const Duration(milliseconds: 1500)), '1.50 s');
    expect(formatTime(null), '');
    expect(formatTime(DateTime(2026, 12, 8, 3, 4, 5, 6)), '03:04:05.006');
  });
}
