// Fails if lean_redux depends on anything beyond the Flutter SDK and `meta`.
//
// Usage: flutter pub deps --json | dart run tool/check_dependencies.dart
import 'dart:convert';
import 'dart:io';

const allowedDirect = {'flutter', 'meta'};

Future<void> main() async {
  final json =
      jsonDecode(await stdin.transform(utf8.decoder).join())
          as Map<String, dynamic>;

  final packages = {
    for (final p in (json['packages'] as List).cast<Map<String, dynamic>>())
      p['name'] as String: p,
  };
  final root = json['root'] as String;
  final direct = (packages[root]!['directDependencies'] as List)
      .cast<String>()
      .toSet();

  final errors = <String>[];

  final unexpected = direct.difference(allowedDirect);
  if (unexpected.isNotEmpty) {
    errors.add('Unexpected direct dependencies: ${unexpected.join(', ')}');
  }

  // Everything reachable at runtime must come from the Flutter SDK, or be `meta`.
  final allowed = {
    root,
    'meta',
    ..._reachable(packages, ['flutter']),
  };
  final runtime = _reachable(packages, direct)..add(root);
  final extra = runtime.difference(allowed);
  if (extra.isNotEmpty) {
    errors.add('Packages not brought by the Flutter SDK: ${extra.join(', ')}');
  }

  if (errors.isNotEmpty) {
    stderr.writeln(errors.join('\n'));
    exit(1);
  }
  stdout.writeln(
    'OK: ${runtime.length - 1} runtime packages, '
    'all from the Flutter SDK or `meta`.',
  );
}

/// Names of the [start] packages and everything they depend on.
Set<String> _reachable(
  Map<String, Map<String, dynamic>> packages,
  Iterable<String> start,
) {
  final seen = <String>{};
  final stack = [...start];
  while (stack.isNotEmpty) {
    final name = stack.removeLast();
    if (!seen.add(name)) continue;
    final deps = packages[name]?['dependencies'] as List? ?? const [];
    stack.addAll(deps.cast<String>());
  }
  return seen;
}
