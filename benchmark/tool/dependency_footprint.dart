// Counts the packages each state management library adds to a Flutter app.
//
// For every library, it creates a throwaway Flutter project that depends on it,
// resolves it, and counts the runtime packages that the Flutter SDK does not
// already bring. Run from the repository root:
//
//   dart run benchmark/tool/dependency_footprint.dart [--json]
import 'dart:convert';
import 'dart:io';

/// Each entry is what an app adds to its pubspec to use that library.
const libraries = <String, Map<String, String>>{
  'lean_redux': {'lean_redux': 'path'},
  'async_redux': {'async_redux': 'any'},
  'flutter_redux': {'flutter_redux': 'any', 'redux': 'any'},
  'flutter_bloc': {'flutter_bloc': 'any'},
  'flutter_riverpod': {'flutter_riverpod': 'any'},
  'provider': {'provider': 'any'},
  'get': {'get': 'any'},
  'flutter_mobx': {'flutter_mobx': 'any', 'mobx': 'any'},
  'signals_flutter': {'signals_flutter': 'any'},
};

Future<void> main(List<String> args) async {
  final repo = Directory.current.absolute.path;
  final results = <Map<String, Object>>[];

  for (final MapEntry(key: name, value: deps) in libraries.entries) {
    final dir = Directory.systemTemp.createTempSync('footprint_');
    try {
      final lines = deps.entries.map(
        (d) => d.value == 'path'
            ? '  ${d.key}:\n    path: ${jsonEncode(repo)}'
            : '  ${d.key}: ${d.value}',
      );
      File('${dir.path}/pubspec.yaml').writeAsStringSync('''
name: footprint_probe
publish_to: none
environment:
  sdk: ">=3.10.0 <4.0.0"
dependencies:
  flutter:
    sdk: flutter
${lines.join('\n')}
''');
      await _run(['pub', 'get'], dir.path);
      final json =
          jsonDecode(await _run(['pub', 'deps', '--json'], dir.path))
              as Map<String, dynamic>;
      results.add(_count(name, deps.keys, json));
    } finally {
      dir.deleteSync(recursive: true);
    }
  }

  results.sort((a, b) => (a['added'] as int).compareTo(b['added'] as int));
  if (args.contains('--json')) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(results));
    return;
  }
  stdout.writeln('| Library | Version | Packages added to your app |');
  stdout.writeln('|---|---|---|');
  for (final r in results) {
    stdout.writeln('| ${r['library']} | ${r['version']} | ${r['added']} |');
  }
}

Map<String, Object> _count(
  String name,
  Iterable<String> direct,
  Map<String, dynamic> json,
) {
  final packages = {
    for (final p in (json['packages'] as List).cast<Map<String, dynamic>>())
      p['name'] as String: p,
  };
  final fromSdk = _reachable(packages, ['flutter']);
  final runtime = _reachable(packages, direct);
  final added = runtime.difference(fromSdk)..remove(json['root']);
  return {
    'library': name,
    'version': packages[name]?['version'] ?? '?',
    'added': added.length,
    'packages': added.toList()..sort(),
  };
}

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

Future<String> _run(List<String> args, String dir) async {
  final result = await Process.run(
    'flutter',
    args,
    workingDirectory: dir,
    runInShell: Platform.isWindows,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      'flutter',
      args,
      '${result.stderr}',
      result.exitCode,
    );
  }
  return result.stdout as String;
}
