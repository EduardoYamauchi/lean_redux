import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The VS Code snippets in snippets/lean_redux.code-snippets, expanded with
/// their default values, must match the regions marked in test/snippets.
/// Those files are analyzed with the rest of the package, so a snippet that
/// stops compiling, or that dart format would change, fails the build.
///
/// After changing a snippet, run this test with UPDATE_SNIPPETS=1 to rewrite
/// the regions, run dart format on test/snippets, and check the diff.
void main() {
  final snippets =
      (jsonDecode(File('snippets/lean_redux.code-snippets').readAsStringSync())
              as Map<String, dynamic>)
          .values
          .cast<Map<String, dynamic>>();

  final files = Directory('test/snippets')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  for (final snippet in snippets) {
    final prefix = snippet['prefix'] as String;

    test('The $prefix snippet compiles as test/snippets shows it.', () {
      expect(snippet['scope'], 'dart');
      final body = (snippet['body'] as List).cast<String>().join('\n');
      final expanded = expand(body);

      final start = '// snippet:start $prefix\n';
      const end = '// snippet:end';
      final file = files.singleWhere(
        (f) => f.readAsStringSync().replaceAll('\r\n', '\n').contains(start),
        orElse: () => fail('No region "$start" in test/snippets.'),
      );
      // Git on Windows may check the files out with CRLF line endings.
      final text = file.readAsStringSync().replaceAll('\r\n', '\n');
      final from = text.indexOf(start) + start.length;
      final to = text.indexOf(end, from);
      final region = text.substring(from, to);

      if (Platform.environment['UPDATE_SNIPPETS'] == '1') {
        file.writeAsStringSync(text.replaceRange(from, to, '$expanded\n'));
        return;
      }
      expect(region.trim(), expanded.trim());
    });
  }

  test('The expansion follows the VS Code snippet syntax.', () {
    expect(expand(r'class ${1:Name}Action {}'), 'class NameAction {}');
    expect(expand(r'${1:a} $1 ${1}'), 'a a a');
    expect(expand(r'x$0y'), 'xy');
    expect(expand(r'${0:f(${2:b})} $2'), 'f(b) b');
    expect(expand(r"'\$${1:n}'"), r"'$n'");
  });
}

/// Replaces each placeholder with its default value, the way VS Code shows a
/// snippet before you type anything. A tab stop with no default takes the
/// default given elsewhere for the same number, or nothing.
String expand(String body) {
  final defaults = <String, String>{};
  // Defaults can be given after their first use, so collect them first.
  _Expander(body, defaults).run();
  return _Expander(body, defaults).run();
}

class _Expander {
  _Expander(this.text, this.defaults);

  final String text;
  final Map<String, String> defaults;
  int i = 0;

  String run({bool nested = false}) {
    final out = StringBuffer();
    while (i < text.length) {
      final c = text[i];
      if (c == r'\' && i + 1 < text.length && '\$}\\'.contains(text[i + 1])) {
        out.write(text[i + 1]);
        i += 2;
      } else if (nested && c == '}') {
        i++;
        return out.toString();
      } else if (c == r'$') {
        out.write(_placeholder());
      } else {
        out.write(c);
        i++;
      }
    }
    return out.toString();
  }

  String _placeholder() {
    i++; // The $.
    final braced = i < text.length && text[i] == '{';
    if (braced) i++;
    final digits = RegExp(r'\d+').matchAsPrefix(text, i)!.group(0)!;
    i += digits.length;
    if (!braced) return defaults[digits] ?? '';
    if (text[i] == '}') {
      i++;
      return defaults[digits] ?? '';
    }
    if (text[i] != ':') {
      throw FormatException('Unsupported snippet syntax', text, i);
    }
    i++;
    final value = run(nested: true);
    defaults.putIfAbsent(digits, () => value);
    return value;
  }
}
