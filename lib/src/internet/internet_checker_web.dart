import 'dart:js_interop';

@JS('navigator.onLine')
external bool get _navigatorOnLine;

/// The browser's `navigator.onLine`.
Future<bool> hasNetwork() async => _navigatorOnLine;
