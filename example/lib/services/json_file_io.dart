import 'package:lean_redux/local_json_persist.dart';
import 'package:lean_redux/local_persist.dart';
import 'package:path_provider/path_provider.dart';

/// A JSON file in the app's support directory, saved with lean_redux's
/// [LocalJsonPersist].
class JsonFile {
  JsonFile(String name) : _file = LocalJsonPersist(name);

  final LocalJsonPersist _file;

  /// Tells lean_redux where to save files. Call once, before the first file.
  static Future<void> setUp() async =>
      LocalPersist.setBaseDirectory(await getApplicationSupportDirectory());

  Future<Object?> load() => _file.load();

  Future<void> save(Object? json) => _file.save(json);

  Future<void> delete() => _file.delete();
}
