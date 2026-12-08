/// On the web this example keeps the state in memory, so a reload starts over.
/// A real app could use the browser's local storage here.
class JsonFile {
  JsonFile(String name);

  Object? _json;

  static Future<void> setUp() async {}

  Future<Object?> load() async => _json;

  Future<void> save(Object? json) async => _json = json;

  Future<void> delete() async => _json = null;
}
