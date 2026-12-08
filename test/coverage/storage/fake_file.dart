import 'dart:io';
import 'dart:typed_data';

/// A [File] that delegates to a real file, but can simulate the file system
/// failing in ways that cannot be triggered deterministically with real files:
/// the file disappearing between the existence check and the actual operation
/// (a race), or the operating system denying access.
///
/// The simulated errors are built exactly like the ones `dart:io` throws.
class FakeFile implements File {
  FakeFile(
    this._real, {
    this.existsOverride,
    this.readError,
    this.deleteError,
    this.lengthError,
  });

  final File _real;

  /// If not null, returned by [existsSync] instead of asking the real file.
  final bool? existsOverride;

  /// If not null, [readAsBytes] completes with this error.
  final Object? readError;

  /// If not null, [deleteSync] throws this error.
  final Object? deleteError;

  /// If not null, [length] completes with this error.
  final Object? lengthError;

  /// The error `dart:io` throws when reading a file that does not exist.
  static PathNotFoundException missingOnRead(String path) =>
      PathNotFoundException(
        path,
        const OSError('No such file or directory', 2),
        'Cannot open file',
      );

  /// The error `dart:io` throws when deleting a file that does not exist.
  static PathNotFoundException missingOnDelete(String path) =>
      PathNotFoundException(
        path,
        const OSError('No such file or directory', 2),
        'Cannot delete file',
      );

  /// The error `dart:io` throws when getting the length of a missing file.
  static PathNotFoundException missingOnLength(String path) =>
      PathNotFoundException(
        path,
        const OSError('No such file or directory', 2),
        'Cannot retrieve length of file',
      );

  /// The error `dart:io` throws when the operating system denies access.
  static FileSystemException permissionDenied(String path, String message) =>
      PathAccessException(
        path,
        const OSError('Permission denied', 13),
        message,
      );

  @override
  String get path => _real.path;

  @override
  bool existsSync() => existsOverride ?? _real.existsSync();

  @override
  Future<Uint8List> readAsBytes() =>
      (readError != null) ? Future.error(readError!) : _real.readAsBytes();

  @override
  void deleteSync({bool recursive = false}) {
    if (deleteError != null) throw deleteError!;
    _real.deleteSync(recursive: recursive);
  }

  @override
  Future<int> length() =>
      (lengthError != null) ? Future.error(lengthError!) : _real.length();

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    await _real.create(recursive: recursive, exclusive: exclusive);
    return this;
  }

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    await _real.writeAsBytes(bytes, mode: mode, flush: flush);
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('FakeFile does not support $invocation.');
}
