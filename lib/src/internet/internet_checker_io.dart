import 'dart:io';

/// Online if any network interface has an address that is neither loopback
/// nor link-local.
Future<bool> hasNetwork() async {
  final interfaces = await NetworkInterface.list(
    includeLoopback: false,
    includeLinkLocal: false,
  );

  return interfaces.any(hasRoutableAddress);
}

/// Exposed for tests.
bool hasRoutableAddress(NetworkInterface interface) => interface.addresses.any(
  (address) => !address.isLoopback && !address.isLinkLocal,
);
