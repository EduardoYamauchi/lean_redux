import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/local_json_persist.dart';
import 'package:lean_redux/local_persist.dart';

import 'fake_file.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('lean_redux_storage_json_');
    LocalPersist.setBaseDirectory(tempDir);
  });

  tearDown(() {
    LocalPersist.setBaseDirectory(null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('LocalJsonPersist.from', () {
    test('saves to and loads from the given file', () async {
      var file = File('${tempDir.path}/custom/data.txt');
      var persist = LocalJsonPersist.from(file);

      expect(persist.dbName, isNull);
      expect(persist.dbSubDir, isNull);
      expect(persist.subDirs, isNull);
      expect(await persist.file(), same(file));

      expect(await persist.exists(), isFalse);
      expect(await persist.length(), 0);
      expect(await persist.load(), isNull);

      await persist.save({
        'name': 'Ann',
        'tags': ['x', 'y'],
      });

      expect(
        utf8.decode(file.readAsBytesSync()),
        '{"name":"Ann","tags":["x","y"]}',
      );
      expect(await persist.exists(), isTrue);
      expect(await persist.length(), 31);
      expect(await persist.load(), {
        'name': 'Ann',
        'tags': ['x', 'y'],
      });
      expect(await persist.loadAsObj(), {
        'name': 'Ann',
        'tags': ['x', 'y'],
      });

      // Saving again overwrites the file.
      await persist.save(42);
      expect(file.readAsStringSync(), '42');
      expect(await persist.load(), 42);

      expect(await persist.delete(), isTrue);
      expect(file.existsSync(), isFalse);
      expect(await persist.delete(), isFalse);
      expect(await persist.load(), isNull);
      expect(await persist.length(), 0);
    });
  });

  group('loadAsObjConverting', () {
    test(
      'converts a single map from the Json sequence file and returns it',
      () async {
        await LocalPersist('person').save([
          {'name': 'Bob'},
        ]);

        var persist = LocalJsonPersist('person');
        expect(await persist.loadAsObjConverting(), {'name': 'Bob'});

        // The '.json' file now holds the object, and the '.db' file is gone.
        var jsonFile = File('${tempDir.path}/db/person.json');
        expect(jsonFile.readAsStringSync(), '{"name":"Bob"}');
        expect(File('${tempDir.path}/db/person.db').existsSync(), isFalse);
      },
    );

    test(
      'returns null when neither the Json nor the sequence file exists',
      () async {
        expect(await LocalJsonPersist('nobody').loadAsObjConverting(), isNull);
      },
    );

    test(
      'throws PersistException when the converted object is not a map',
      () async {
        await LocalPersist('numbers').save([
          [1, 2, 3],
        ]);

        var persist = LocalJsonPersist('numbers');
        await expectLater(
          persist.loadAsObjConverting(),
          throwsA(
            isA<PersistException>().having(
              (e) => e.error,
              'error',
              'Not an object: [1, 2, 3]',
            ),
          ),
        );

        // The conversion itself still happened before the type check.
        expect(await persist.load(), [1, 2, 3]);
        expect(File('${tempDir.path}/db/numbers.db').existsSync(), isFalse);
      },
    );

    test(
      'throws PersistException when the Json file holds a non map',
      () async {
        var persist = LocalJsonPersist('text');
        await persist.save('just text');

        await expectLater(
          persist.loadAsObjConverting(),
          throwsA(isA<PersistException>()),
        );
      },
    );
  });

  group('simpleObjsToString', () {
    test('returns null for null', () {
      expect(LocalJsonPersist.simpleObjsToString(null), isNull);
    });

    test('lists each object with its runtime type, one per line', () {
      expect(
        LocalJsonPersist.simpleObjsToString([
          1,
          'abc',
          null,
          [true],
        ]),
        '1 (int)\n'
        'abc (String)\n'
        'null (Null)\n'
        '[true] (List<bool>)',
      );
    });
  });

  group('File system errors', () {
    late File realFile;

    setUp(() {
      realFile = File('${tempDir.path}/errors.json');
      realFile.writeAsStringSync('{"a":1}');
    });

    test('load rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(realFile.path, 'Cannot open file');
      var persist = LocalJsonPersist.from(FakeFile(realFile, readError: error));

      await expectLater(persist.load(), throwsA(same(error)));
    });

    test('loadConverting rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(realFile.path, 'Cannot open file');
      var persist = LocalJsonPersist.from(FakeFile(realFile, readError: error));

      await expectLater(
        persist.loadConverting(isList: false),
        throwsA(same(error)),
      );
    });

    test('loadConverting reads the Json file when it exists', () async {
      var persist = LocalJsonPersist.from(realFile);
      expect(await persist.loadConverting(isList: true), {'a': 1});
    });

    test('delete rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(
        realFile.path,
        'Cannot delete file',
      );
      var persist = LocalJsonPersist.from(
        FakeFile(realFile, deleteError: error),
      );

      await expectLater(persist.delete(), throwsA(same(error)));
      expect(realFile.existsSync(), isTrue);
    });

    test(
      'load returns null when the file disappears after the existence check',
      () async {
        var persist = LocalJsonPersist.from(
          FakeFile(
            realFile,
            existsOverride: true,
            readError: FakeFile.missingOnRead(realFile.path),
          ),
        );

        expect(await persist.load(), isNull);
      },
    );

    test(
      'loadConverting falls back to the Json sequence file when the Json file '
      'disappears after the existence check',
      () async {
        await LocalPersist('race').save(['from sequence']);
        var jsonPath = '${tempDir.path}/db/race.json';
        var dbFile = File('${tempDir.path}/db/race.db');
        var fakeJsonFile = FakeFile(
          File(jsonPath),
          existsOverride: true,
          readError: FakeFile.missingOnRead(jsonPath),
        );

        Object? result = await IOOverrides.runZoned(
          () => LocalJsonPersist('race').loadConverting(isList: false),
          // Compares the file name only: the separators differ on Windows.
          createFile: (path) =>
              path.endsWith('race.json') ? fakeJsonFile : dbFile,
        );

        expect(result, 'from sequence');
      },
    );

    test(
      'delete returns false when the file disappears after the existence check',
      () async {
        var persist = LocalJsonPersist.from(
          FakeFile(
            realFile,
            existsOverride: true,
            deleteError: FakeFile.missingOnDelete(realFile.path),
          ),
        );

        expect(await persist.delete(), isFalse);
      },
    );

    test(
      'length returns 0 when the file disappears after the existence check',
      () async {
        var persist = LocalJsonPersist.from(
          FakeFile(
            realFile,
            existsOverride: true,
            lengthError: FakeFile.missingOnLength(realFile.path),
          ),
        );

        expect(await persist.length(), 0);
      },
    );
  });
}
