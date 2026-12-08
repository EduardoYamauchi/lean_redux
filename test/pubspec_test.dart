// Guards the promise that lean_redux brings nothing the Flutter SDK doesn't.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The top-level sections of a pubspec, each with the keys one level below.
///
/// It reads only the subset of YAML that `pubspec.yaml` uses. An inline value
/// such as `dependencies: {http: any}` counts as an entry of its own.
Map<String, List<String>> sectionsOf(String pubspec) {
  final sections = <String, List<String>>{};
  String? current;
  for (final rawLine in pubspec.split('\n')) {
    final line = rawLine.split(' #').first.trimRight();
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final top = RegExp(r'^([A-Za-z_][A-Za-z0-9_]*):').firstMatch(line);
    if (top != null) {
      current = top.group(1)!;
      final entries = sections.putIfAbsent(current, () => <String>[]);
      final inline = line.substring(top.end).trim();
      if (inline.isNotEmpty) entries.add(inline);
      continue;
    }
    final nested = RegExp(r'^  ([A-Za-z0-9_]+):').firstMatch(line);
    if (nested != null && current != null) {
      sections[current]!.add(nested.group(1)!);
    }
  }
  return sections;
}

void main() {
  final sections = sectionsOf(File('pubspec.yaml').readAsStringSync());

  test('The only dependencies are flutter and meta.', () {
    expect(sections['dependencies'], unorderedEquals(['flutter', 'meta']));
  });

  test('The only development dependency is flutter_test.', () {
    expect(sections['dev_dependencies'], ['flutter_test']);
  });

  test('No dependency is overridden.', () {
    expect(sections.containsKey('dependency_overrides'), isFalse);
  });

  test('The parser sees what it has to see.', () {
    final parsed = sectionsOf('''
name: example
dependencies:
  http: ^1.0.0
  # a comment
  other:
    path: ../other
dev_dependencies: {test: any}
dependency_overrides:
  http: any # pinned for a test
''');
    expect(parsed['dependencies'], ['http', 'other']);
    expect(parsed['dev_dependencies'], ['{test: any}']);
    expect(parsed['dependency_overrides'], ['http']);
  });

  test('lib/ imports only the SDKs, meta and itself.', () {
    final packages = <String>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in RegExp(
        r'''^\s*(?:import|export|part|if \([a-z._]+\))\s+'([^']+)''',
        multiLine: true,
      ).allMatches(file.readAsStringSync())) {
        final uri = match.group(1)!;
        if (uri.startsWith('package:')) {
          packages.add(uri.substring(0, uri.indexOf('/')));
        }
      }
    }
    expect(
      packages.difference({
        'package:flutter',
        'package:meta',
        'package:lean_redux',
      }),
      isEmpty,
    );
  });
}
