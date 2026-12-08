import 'dart:io';

/// Online if any network interface has an address that is neither loopback
/// nor link-local.
Future<bool> hasNetwork() async {
  final interfaces = await NetworkInterface.list(
    includeLoopback: false,
    includeLinkLocal: false,
  );

  return interfaces.any((interface) => hasRoutableAddress(interface.addresses));
}

/// Exposed for tests. Takes the addresses instead of a [NetworkInterface]
/// because the type of [NetworkInterface.addresses] differs between Dart
/// versions.
bool hasRoutableAddress(Iterable<InternetAddress> addresses) =>
    addresses.any((address) => !address.isLoopback && !address.isLinkLocal);
