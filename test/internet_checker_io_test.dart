import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/src/internet/internet_checker_io.dart';

void main() {
  NetworkInterface interface(List<String> addresses) =>
      _FakeInterface(addresses.map(InternetAddress.new).toList());

  test('An interface with a routable IPv4 address counts as online.', () {
    expect(hasRoutableAddress(interface(['192.168.0.10'])), isTrue);
  });

  test('An interface with a global IPv6 address counts as online.', () {
    expect(hasRoutableAddress(interface(['2001:db8::1'])), isTrue);
  });

  test('Loopback and link-local addresses do not count.', () {
    expect(hasRoutableAddress(interface(['127.0.0.1'])), isFalse);
    expect(hasRoutableAddress(interface(['::1'])), isFalse);
    expect(hasRoutableAddress(interface(['169.254.10.20'])), isFalse);
    expect(hasRoutableAddress(interface(['fe80::1'])), isFalse);
    expect(hasRoutableAddress(interface([])), isFalse);
  });

  test('One routable address among others is enough.', () {
    expect(hasRoutableAddress(interface(['fe80::1', '10.0.0.2'])), isTrue);
  });

  test('hasNetwork completes on this machine.', () async {
    expect(await hasNetwork(), isA<bool>());
  });
}

class _FakeInterface implements NetworkInterface {
  _FakeInterface(this.addresses);

  @override
  final List<InternetAddress> addresses;

  @override
  int get index => 0;

  @override
  String get name => 'fake0';
}
