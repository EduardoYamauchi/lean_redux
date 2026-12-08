// Fails if line coverage in coverage/lcov.info is below the given minimum.
//
// Usage: dart run tool/check_coverage.dart 69
import 'dart:io';

void main(List<String> args) {
  final minimum = double.parse(args.single);
  var found = 0, hit = 0;
  for (final line in File('coverage/lcov.info').readAsLinesSync()) {
    if (line.startsWith('LF:')) found += int.parse(line.substring(3));
    if (line.startsWith('LH:')) hit += int.parse(line.substring(3));
  }
  final percent = found == 0 ? 0.0 : 100 * hit / found;
  final summary =
      'Line coverage: ${percent.toStringAsFixed(1)}% '
      '($hit of $found lines). Minimum: $minimum%.';
  if (percent < minimum) {
    stderr.writeln(summary);
    exit(1);
  }
  stdout.writeln(summary);
}
