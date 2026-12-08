import 'dart:convert';

import 'package:vm_service/vm_service.dart';

import 'model.dart';

/// Turns the objects the VM service returns into state nodes, so the extension
/// can show the fields of any class, not only the ones lean_redux can describe
/// inside the app.

/// The node of one field, element or entry of an object.
StateNode nodeFromRef(String? name, Object? ref) {
  if (ref is! InstanceRef) {
    final text = ref is Sentinel ? (ref.valueAsString ?? 'gone') : '?';
    return StateNode(name: name, type: '', value: text, children: []);
  }
  final type = _type(ref.kind, ref.classRef);
  switch (ref.kind) {
    case InstanceKind.kNull:
      return StateNode(name: name, type: 'Null', value: 'null', children: []);
    case InstanceKind.kBool || InstanceKind.kInt || InstanceKind.kDouble:
      return StateNode(
        name: name,
        type: type,
        value: ref.valueAsString ?? '',
        children: [],
      );
    case InstanceKind.kString:
      final cut = ref.valueAsStringIsTruncated == true ? '…' : '';
      return StateNode(
        name: name,
        type: 'String',
        value: '${jsonEncode(ref.valueAsString ?? '')}$cut',
        children: [],
      );
    case InstanceKind.kClosure:
      return StateNode(name: name, type: type, value: 'closure', children: []);
  }
  final length = _length(ref.kind, ref.length);
  return StateNode(
    name: name,
    type: type,
    value: length != null ? 'length: $length' : (ref.valueAsString ?? ''),
    objectId: ref.id,
    children: [],
  );
}

/// The node of an object, with its fields, elements or entries as children.
StateNode nodeFromInstance(Instance instance) {
  final children = <StateNode>[
    for (final field in instance.fields ?? const <BoundField>[])
      nodeFromRef('${field.name ?? field.decl?.name ?? '?'}', field.value),
    for (final (index, element) in (instance.elements ?? const []).indexed)
      nodeFromRef('[${(instance.offset ?? 0) + index}]', element),
    for (final entry in instance.associations ?? const <MapAssociation>[])
      nodeFromRef(_keyName(entry.key), entry.value),
  ];
  final length = _length(instance.kind, instance.length);
  final count = instance.count;
  if (length != null && count != null && count < length) {
    children.add(
      StateNode(
        name: null,
        type: '…',
        value: '${length - count} more not shown',
        children: [],
      ),
    );
  }
  return StateNode(
    name: null,
    type: _type(instance.kind, instance.classRef),
    value: length != null ? 'length: $length' : '',
    children: children,
  );
}

/// The type to show: the public one for the VM's own classes, like `int`
/// for `_Smi`, and the class name for the others.
String _type(String? kind, ClassRef? classRef) => switch (kind) {
  InstanceKind.kInt => 'int',
  InstanceKind.kDouble => 'double',
  InstanceKind.kBool => 'bool',
  InstanceKind.kString => 'String',
  InstanceKind.kList => 'List',
  InstanceKind.kMap => 'Map',
  InstanceKind.kSet => 'Set',
  _ => classRef?.name ?? kind ?? '',
};

/// The VM also gives the field count of plain objects and records as their
/// length, which says nothing useful.
int? _length(String? kind, int? length) =>
    (kind == InstanceKind.kPlainInstance || kind == InstanceKind.kRecord)
    ? null
    : length;

String _keyName(Object? key) {
  if (key is! InstanceRef) return '?';
  return switch (key.kind) {
    InstanceKind.kString => key.valueAsString ?? '',
    InstanceKind.kNull ||
    InstanceKind.kBool ||
    InstanceKind.kInt ||
    InstanceKind.kDouble => key.valueAsString ?? '',
    _ => key.classRef?.name ?? '?',
  };
}
