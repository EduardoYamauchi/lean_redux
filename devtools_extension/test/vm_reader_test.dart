import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux_devtools/src/vm_reader.dart';
import 'package:vm_service/vm_service.dart';

Map<String, Object?> cls(String name) => {
  'type': '@Class',
  'id': 'classes/$name',
  'name': name,
};

Map<String, Object?> ref(
  String kind,
  String className, {
  String id = 'objects/1',
  String? value,
  bool truncated = false,
  int? length,
}) => {
  'type': '@Instance',
  'id': id,
  'kind': kind,
  'class': cls(className),
  'valueAsString': ?value,
  if (truncated) 'valueAsStringIsTruncated': true,
  'length': ?length,
};

InstanceRef instanceRef(Map<String, Object?> json) => InstanceRef.parse(json)!;

void main() {
  group('nodeFromRef', () {
    test('primitives are leaves', () {
      final nul = nodeFromRef('a', instanceRef(ref('Null', 'Null')));
      expect((nul.name, nul.type, nul.value), ('a', 'Null', 'null'));

      final number = nodeFromRef(
        'n',
        instanceRef(ref('Int', '_Smi', value: '3')),
      );
      expect((number.type, number.value, number.objectId), ('int', '3', null));

      final real = nodeFromRef(
        'd',
        instanceRef(ref('Double', '_Double', value: '1.5')),
      );
      expect(real.type, 'double');

      final flag = nodeFromRef(
        'b',
        instanceRef(ref('Bool', 'bool', value: 'true')),
      );
      expect((flag.type, flag.value), ('bool', 'true'));
    });

    test('strings are quoted, and marked when cut', () {
      final text = nodeFromRef(
        's',
        instanceRef(ref('String', '_OneByteString', value: 'a"b')),
      );
      expect((text.type, text.value), ('String', r'"a\"b"'));

      final cut = nodeFromRef(
        's',
        instanceRef(
          ref('String', '_OneByteString', value: 'abc', truncated: true),
        ),
      );
      expect(cut.value, '"abc"…');
    });

    test('closures are leaves', () {
      final closure = nodeFromRef('f', instanceRef(ref('Closure', '_Closure')));
      expect((closure.value, closure.objectId), ('closure', null));
    });

    test('objects and collections keep their id to be read later', () {
      final object = nodeFromRef(
        'user',
        instanceRef(ref('PlainInstance', 'User', id: 'objects/9', length: 3)),
      );
      expect(
        (object.type, object.value, object.objectId),
        ('User', '', 'objects/9'),
      );

      final list = nodeFromRef(
        'items',
        instanceRef(ref('List', '_GrowableList', length: 4)),
      );
      expect((list.type, list.value), ('List', 'length: 4'));
      expect(list.objectId, 'objects/1');

      final set = nodeFromRef(
        'tags',
        instanceRef(ref('Set', '_Set', length: 1)),
      );
      expect(set.type, 'Set');

      final record = nodeFromRef(
        'pair',
        instanceRef(ref('Record', '_Record', length: 2)),
      );
      expect((record.type, record.value), ('_Record', ''));
    });

    test('a sentinel or anything else says so', () {
      final expired = nodeFromRef(
        'x',
        Sentinel(kind: SentinelKind.kExpired, valueAsString: '<expired>'),
      );
      expect(expired.value, '<expired>');
      expect(nodeFromRef('x', null).value, '?');
      expect(nodeFromRef('x', Sentinel(kind: 'Expired')).value, 'gone');
    });
  });

  group('nodeFromInstance', () {
    test('a plain object shows its fields', () {
      final instance = Instance.parse({
        'type': 'Instance',
        'id': 'objects/1',
        'kind': 'PlainInstance',
        'class': cls('AppState'),
        'length': 2,
        'fields': [
          {
            'type': 'BoundField',
            'name': 'counter',
            'value': ref('Int', '_Smi', value: '1'),
          },
          {
            'type': 'BoundField',
            'decl': {
              'type': '@Field',
              'id': 'fields/1',
              'name': 'description',
              'owner': cls('AppState'),
              'declaredType': {
                'type': '@Instance',
                'id': 't/1',
                'kind': 'Type',
                'class': cls('_Type'),
              },
              'const': false,
              'final': true,
              'static': false,
            },
            'value': ref('String', '_OneByteString', value: 'one'),
          },
        ],
      })!;
      final node = nodeFromInstance(instance);
      expect(node.type, 'AppState');
      expect(node.value, '');
      expect(node.children.map((c) => '${c.name}=${c.value}'), [
        'counter=1',
        'description="one"',
      ]);
    });

    test('a list shows its elements, and how many it left out', () {
      final instance = Instance.parse({
        'type': 'Instance',
        'id': 'objects/2',
        'kind': 'List',
        'class': cls('_GrowableList'),
        'length': 5,
        'offset': 0,
        'count': 2,
        'elements': [
          ref('Int', '_Smi', value: '7'),
          ref('Int', '_Smi', value: '8'),
        ],
      })!;
      final node = nodeFromInstance(instance);
      expect(node.value, 'length: 5');
      expect(node.children.map((c) => '${c.name}=${c.value}'), [
        '[0]=7',
        '[1]=8',
        'null=3 more not shown',
      ]);
    });

    test('a map shows its entries by key', () {
      final instance = Instance.parse({
        'type': 'Instance',
        'id': 'objects/3',
        'kind': 'Map',
        'class': cls('_Map'),
        'length': 4,
        'associations': [
          {
            'type': 'MapAssociation',
            'key': ref('String', '_OneByteString', value: 'ada'),
            'value': ref('Int', '_Smi', value: '1'),
          },
          {
            'type': 'MapAssociation',
            'key': ref('Int', '_Smi', value: '2'),
            'value': ref('Bool', 'bool', value: 'true'),
          },
          {
            'type': 'MapAssociation',
            'key': ref('PlainInstance', 'UserId'),
            'value': ref('Null', 'Null'),
          },
          {
            'type': 'MapAssociation',
            'key': {
              'type': 'Sentinel',
              'kind': 'Expired',
              'valueAsString': '?',
            },
            'value': ref('Null', 'Null'),
          },
        ],
      })!;
      final node = nodeFromInstance(instance);
      expect(node.type, 'Map');
      expect(node.children.map((c) => c.name), ['ada', '2', 'UserId', '?']);
    });
  });
}
