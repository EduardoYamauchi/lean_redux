/// Used on platforms without `dart:io` or `dart:js_interop`. Assumes online.
Future<bool> hasNetwork() async => true;
