import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/local_persist.dart';

import 'fake_file.dart';

/// Returns a JSON string literal that is exactly [size] bytes long in UTF-8.
String jsonStringOfSize(int size) => 'a' * (size - 2);

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('lean_redux_storage_');
    LocalPersist.setBaseDirectory(tempDir);
  });

  tearDown(() {
    LocalPersist.setBaseDirectory(null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('LocalPersist.from', () {
    test(
      'saves to and loads from the given file, as a Json sequence',
      () async {
        var file = File('${tempDir.path}/custom/sequence.bin');
        var persist = LocalPersist.from(file);

        expect(persist.dbName, isNull);
        expect(persist.dbSubDir, isNull);
        expect(persist.subDirs, isNull);
        expect(await persist.file(), same(file));

        expect(await persist.exists(), isFalse);
        expect(await persist.length(), 0);
        expect(await persist.load(), isNull);

        await persist.save(['Hi', 7]);

        // Each object is written as a 2 byte big-endian size, followed by its
        // UTF-8 Json.
        expect(file.readAsBytesSync(), [
          0,
          4,
          ...utf8.encode('"Hi"'),
          0,
          1,
          55,
        ]);
        expect(await persist.exists(), isTrue);
        expect(await persist.length(), 9);
        expect(await persist.load(), ['Hi', 7]);

        await persist.save([
          {'a': 1},
        ], append: true);
        expect(await persist.load(), [
          'Hi',
          7,
          {'a': 1},
        ]);

        expect(await persist.delete(), isTrue);
        expect(file.existsSync(), isFalse);
        expect(await persist.delete(), isFalse);
        expect(await persist.load(), isNull);
        expect(await persist.length(), 0);
      },
    );

    test('saves and loads a single Json to the given file', () async {
      var file = File('${tempDir.path}/single.json');
      var persist = LocalPersist.from(file);

      expect(await persist.loadJson(), isNull);

      await persist.saveJson({
        'list': [1, 2],
        'text': 'é',
      });

      expect(utf8.decode(file.readAsBytesSync()), '{"list":[1,2],"text":"é"}');
      expect(await persist.loadJson(), {
        'list': [1, 2],
        'text': 'é',
      });
    });
  });

  group('File system errors', () {
    late File realFile;

    setUp(() {
      realFile = File('${tempDir.path}/errors.db');
      realFile.writeAsBytesSync(LocalPersist.encode(['content']));
    });

    test('load rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(realFile.path, 'Cannot open file');
      var persist = LocalPersist.from(FakeFile(realFile, readError: error));

      await expectLater(persist.load(), throwsA(same(error)));
    });

    test('loadJson rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(realFile.path, 'Cannot open file');
      var persist = LocalPersist.from(FakeFile(realFile, readError: error));

      await expectLater(persist.loadJson(), throwsA(same(error)));
    });

    test('delete rethrows errors other than a missing file', () async {
      var error = FakeFile.permissionDenied(
        realFile.path,
        'Cannot delete file',
      );
      var persist = LocalPersist.from(FakeFile(realFile, deleteError: error));

      await expectLater(persist.delete(), throwsA(same(error)));
      expect(realFile.existsSync(), isTrue);
    });

    test(
      'load returns null when the file disappears after the existence check',
      () async {
        var persist = LocalPersist.from(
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
      'loadJson returns null when the file disappears after the existence check',
      () async {
        var persist = LocalPersist.from(
          FakeFile(
            realFile,
            existsOverride: true,
            readError: FakeFile.missingOnRead(realFile.path),
          ),
        );

        expect(await persist.loadJson(), isNull);
      },
    );

    test(
      'delete returns false when the file disappears after the existence check',
      () async {
        var persist = LocalPersist.from(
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
        var persist = LocalPersist.from(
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

  group('Json sequence object size limit', () {
    test('an object of up to 65535 bytes round trips', () async {
      var text = jsonStringOfSize(65535);
      var encoded = LocalPersist.encode([text, 1]);

      expect(encoded.sublist(0, 2), [255, 255]);
      expect(LocalPersist.decode(encoded), [text, 1]);

      var persist = LocalPersist('big');
      await persist.save([text]);
      expect(await persist.load(), [text]);
    });

    test('an object larger than 65535 bytes throws PersistException', () async {
      var text = jsonStringOfSize(LocalPersist.maxJsonSize + 1);

      expect(
        () => LocalPersist.encode(['ok', text]),
        throwsA(
          isA<PersistException>().having(
            (e) => e.error,
            'error',
            'Size is 65536 but max is 65535 bytes.',
          ),
        ),
      );

      var persist = LocalPersist('too_big');
      await expectLater(persist.save([text]), throwsA(isA<PersistException>()));

      // Nothing was written.
      expect(await persist.length(), 0);
    });

    test(
      'an object of exactly 65535 bytes, the largest allowed, round trips',
      () async {
        var text = jsonStringOfSize(LocalPersist.maxJsonSize);
        Uint8List encoded = LocalPersist.encode([text]);

        expect(LocalPersist.decode(encoded), [text]);
      },
    );
  });
}
