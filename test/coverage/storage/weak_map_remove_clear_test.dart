import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/src/vendor/weak_map/weak_map_lib.dart';

void main() {
  test('remove deletes keys stored in the expando and in the regular map', () {
    var map = WeakMap<Object, String?>();
    var objectKey = Object();
    var otherObjectKey = Object();

    map[objectKey] = 'object';
    map[otherObjectKey] = 'other';
    map['text'] = 'string';
    map[42] = 'number';

    map.remove(objectKey);
    map.remove('text');

    expect(map.contains(objectKey), isFalse);
    expect(map[objectKey], isNull);
    expect(map.contains('text'), isFalse);
    expect(() => map.getOrThrow('text'), throwsStateError);

    // Entries that were not removed are untouched.
    expect(map[otherObjectKey], 'other');
    expect(map[42], 'number');

    // A removed key can be added again.
    map[objectKey] = 'again';
    expect(map[objectKey], 'again');
  });

  test('clear removes every entry, both object and primitive keys', () {
    var map = WeakMap<Object?, int?>();
    var objectKey = Object();

    map[objectKey] = 1;
    map['text'] = 2;
    map[true] = 3;
    map[null] = 4;

    map.clear();

    expect(map.contains(objectKey), isFalse);
    expect(map.contains('text'), isFalse);
    expect(map.contains(true), isFalse);
    expect(map.contains(null), isFalse);

    // The map is still usable after being cleared.
    map[objectKey] = 5;
    map['text'] = 6;
    expect(map[objectKey], 5);
    expect(map['text'], 6);
  });

  test('get returns null for a missing object key when the value type is not '
      'nullable', () {
    var map = WeakMap<Object, String>();
    var objectKey = Object();

    expect(map.get(objectKey), isNull);
    expect(map.contains(objectKey), isFalse);
  });

  test('getOrThrow throws for a missing object key', () {
    var map = WeakMap<Object, String?>();
    var objectKey = Object();
    map[objectKey] = 'value';
    map.remove(objectKey);

    expect(() => map.getOrThrow(objectKey), throwsStateError);
  });
}
