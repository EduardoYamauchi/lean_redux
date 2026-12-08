import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/local_json_persist.dart';
import 'package:lean_redux/local_persist.dart';

void main() {
  final sep = Platform.pathSeparator;
  late Directory tempDir;

  setUp(() => tempDir = Directory.systemTemp.createTempSync('lean_redux_'));

  tearDown(() {
    LocalPersist.setBaseDirectory(null);
    tempDir.deleteSync(recursive: true);
  });

  test('setBaseDirectory decides where files are saved.', () async {
    LocalPersist.setBaseDirectory(tempDir);
    expect(LocalPersist.baseDirectory, tempDir);

    final persist = LocalPersist('abc');
    await persist.save(['x']);
    expect((await persist.file()).path, '${tempDir.path}${sep}db${sep}abc.db');
    expect(File('${tempDir.path}${sep}db${sep}abc.db').existsSync(), isTrue);

    final json = LocalJsonPersist('abc');
    await json.save({'a': 1});
    expect((await json.file()).path, '${tempDir.path}${sep}db${sep}abc.json');
  });

  test(
    'Under flutter test, the default is the system temp directory.',
    () async {
      LocalPersist.setBaseDirectory(null);
      await LocalPersist.useBaseDirectory();
      expect(LocalPersist.baseDirectory!.path, Directory.systemTemp.path);
    },
  );

  test('useBaseDirectory can be replaced.', () async {
    final original = LocalPersist.useBaseDirectory;
    addTearDown(() => LocalPersist.useBaseDirectory = original);

    LocalPersist.setBaseDirectory(null);
    LocalPersist.useBaseDirectory = () async =>
        LocalPersist.setBaseDirectory(tempDir);

    final file = await LocalPersist('xyz').file();
    expect(file.path, '${tempDir.path}${sep}db${sep}xyz.db');
  });

  test('joinPath skips empty segments.', () {
    expect(LocalPersist.joinPath(['a', '', 'b', 'c.db']), 'a${sep}b${sep}c.db');
  });
}
