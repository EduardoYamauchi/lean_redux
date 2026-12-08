import 'dart:async';

import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/foundation.dart';
import 'package:vm_service/vm_service.dart';

import 'connection.dart';
import 'model.dart';
import 'vm_reader.dart';

/// Talks to the app through the VM service that DevTools is connected to.
class VmConnection implements Connection {
  VmConnection() {
    serviceManager.connectedState.addListener(_listen);
    _listen();
  }

  static const _prefix = 'lean_redux:';

  final _events = StreamController<(String, Map<String, Object?>)>.broadcast();
  StreamSubscription<Event>? _subscription;

  @override
  Stream<(String, Map<String, Object?>)> get events => _events.stream;

  @override
  ValueListenable<bool> get available => serviceManager.serviceExtensionManager
      .hasServiceExtension('ext.lean_redux.enable');

  @override
  Future<Map<String, Object?>> call(
    String method, [
    Map<String, String> args = const {},
  ]) async {
    final response = await serviceManager.callServiceExtensionOnMainIsolate(
      'ext.lean_redux.$method',
      args: args,
    );
    return (response.json ?? const {}).cast<String, Object?>();
  }

  @override
  Future<StateNode?> readObject(String objectId) async {
    final service = serviceManager.service;
    final isolate = serviceManager.isolateManager.mainIsolate.value?.id;
    if (service == null || isolate == null) return null;
    final object = await service.getObject(isolate, objectId, count: 200);
    return object is Instance ? nodeFromInstance(object) : null;
  }

  void _listen() {
    unawaited(_subscription?.cancel());
    _subscription = serviceManager.service?.onExtensionEvent.listen((event) {
      final kind = event.extensionKind;
      if (kind == null || !kind.startsWith(_prefix)) return;
      _events.add((
        kind.substring(_prefix.length),
        (event.extensionData?.data ?? const {}).cast<String, Object?>(),
      ));
    });
  }
}
