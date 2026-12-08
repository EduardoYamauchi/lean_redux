// Runs the dispatch benchmark compiled ahead of time, in release mode. Build
// and run it with `tool/run_aot_benchmark.sh`. See lib/dispatch_benchmark.dart.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:lean_redux_benchmark/dispatch_benchmark.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  stdout.writeln(await runDispatchBenchmark());
  await stdout.flush();
  exit(0);
}
