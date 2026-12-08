import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lean_redux_devtools/src/connection.dart';
import 'package:lean_redux_devtools/src/model.dart';

/// A connection that the test drives: it sends events and answers calls.
class FakeConnection implements Connection {
  final _events = StreamController<(String, Map<String, Object?>)>.broadcast(
    sync: true,
  );

  @override
  final ValueNotifier<bool> available = ValueNotifier(false);

  final calls = <(String, Map<String, String>)>[];
  int protocol = 1;
  List<Map<String, Object?>> storeList = [
    {'id': 1, 'stateType': 'AppState'},
  ];
  Map<String, Object?> state = {'t': 'int', 'v': '0'};

  /// The versions the app keeps, as version to state.
  Map<int, Map<String, Object?>> versions = {};

  /// The objects [readObject] reads, as id to node. Others fail.
  Map<String, Map<String, Object?>> objects = {};
  final objectReads = <String>[];
  Object? failWith;

  /// When set, calls wait for it before they answer.
  Future<void>? gate;

  @override
  Future<StateNode?> readObject(String objectId) async {
    objectReads.add(objectId);
    final json = objects[objectId];
    if (json == null) throw StateError('no object $objectId');
    return StateNode.fromJson(json);
  }

  @override
  Stream<(String, Map<String, Object?>)> get events => _events.stream;

  void send(String kind, Map<String, Object?> data) =>
      _events.add((kind, data));

  @override
  Future<Map<String, Object?>> call(
    String method, [
    Map<String, String> args = const {},
  ]) async {
    calls.add((method, args));
    if (failWith != null) throw failWith!;
    if (gate != null) await gate;
    return switch (method) {
      'enable' => {'protocol': protocol, 'stores': storeList},
      'state' when args['version'] != null => _version(
        int.parse(args['version']!),
      ),
      'state' => {
        'protocol': protocol,
        'store': 1,
        'state': state,
        'dispatchCount': 4,
        'reduceCount': 3,
      },
      _ => {'protocol': protocol},
    };
  }

  Map<String, Object?> _version(int version) => {
    'protocol': protocol,
    'store': 1,
    'version': version,
    'kept': versions.containsKey(version),
    'state': ?versions[version],
    'before': ?versions[version - 1],
  };
}

Map<String, Object?> dispatchEvent(
  int seq,
  String action, {
  int store = 1,
  int time = 1000,
}) => {
  'store': store,
  'seq': seq,
  'action': action,
  'text': 'Action $action',
  'time': time,
};

Map<String, Object?> endEvent(
  int? seq,
  String action, {
  int store = 1,
  int time = 3500,
  int? version,
  bool changed = false,
  String? error,
  bool userException = false,
  bool swallowed = false,
}) => {
  'store': store,
  'seq': seq,
  'action': action,
  'time': time,
  'error': ?error,
  if (userException) 'userException': true,
  if (swallowed) 'swallowed': true,
  'stateChanged': changed,
  'version': ?version,
  'dispatchCount': seq ?? 0,
  'reduceCount': seq ?? 0,
};

Map<String, Object?> counterState(int counter, {String name = 'Ada'}) => {
  't': 'AppState',
  'v': 'AppState',
  'c': [
    {'n': 'counter', 't': 'int', 'v': '$counter'},
    {'n': 'name', 't': 'String', 'v': '"$name"'},
  ],
};
