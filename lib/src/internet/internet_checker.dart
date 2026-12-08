import 'internet_checker_stub.dart'
    if (dart.library.io) 'internet_checker_io.dart'
    if (dart.library.js_interop) 'internet_checker_web.dart'
    as platform;

/// Returns `true` if the device seems to be connected to a network.
///
/// Used by mixins [CheckInternet], [AbortWhenNoInternet] and
/// [UnlimitedRetryCheckInternet]. Set it with [Store.internetChecker].
typedef InternetChecker = Future<bool> Function();

/// The default [InternetChecker]. It uses only the Dart SDK:
///
/// - Native platforms (`dart:io`): online if any network interface has an
///   address that is neither loopback nor link-local.
/// - Web (`dart:js_interop`): the browser's `navigator.onLine`.
/// - Anything else: always `true`.
///
/// Like `connectivity_plus`, this tells whether the device has a network, not
/// whether a given server is reachable. If you need a different check (for
/// example, `connectivity_plus` or pinging your own backend), set
/// [Store.internetChecker] to your own function.
Future<bool> defaultInternetChecker() => platform.hasNetwork();
