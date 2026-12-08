// Picks the file implementation for the platform: dart:io where it exists, and
// memory on the web.
export 'json_file_memory.dart' if (dart.library.io) 'json_file_io.dart';
