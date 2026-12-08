import 'dart:async';

import 'package:flutter/foundation.dart';

import 'model.dart';

/// How the extension talks to the app. [VmConnection] talks to the real app
/// through DevTools. Tests use a fake.
abstract class Connection {
  /// Events whose kind starts with `lean_redux:`, without the prefix.
  Stream<(String kind, Map<String, Object?> data)> get events;

  /// Whether the app registered lean_redux's service extensions, which happens
  /// when it creates its first store. It goes back to false when the app
  /// restarts.
  ValueListenable<bool> get available;

  /// Reads an object of the app by its VM service id. Null when it cannot.
  Future<StateNode?> readObject(String objectId);

  /// Calls `ext.lean_redux.<method>` and returns its JSON answer.
  Future<Map<String, Object?>> call(
    String method, [
    Map<String, String> args = const {},
  ]);
}
