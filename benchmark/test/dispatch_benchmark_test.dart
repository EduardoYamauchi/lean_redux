// Runs the dispatch benchmark in JIT mode. See lib/dispatch_benchmark.dart.
//
//   cd benchmark && flutter test --reporter expanded test/dispatch_benchmark_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux_benchmark/dispatch_benchmark.dart';

void main() {
  test(
    'State updates, median of $rounds rounds',
    () async {
      // ignore: avoid_print
      print(await runDispatchBenchmark());
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
