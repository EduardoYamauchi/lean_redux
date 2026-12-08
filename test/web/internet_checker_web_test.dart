@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/src/internet/internet_checker.dart';

void main() {
  test('On the web, the default checker reads navigator.onLine.', () async {
    // A headless browser in CI reports `true`. The point is that the web
    // implementation is selected and runs without throwing.
    expect(await defaultInternetChecker(), isTrue);
  });
}
