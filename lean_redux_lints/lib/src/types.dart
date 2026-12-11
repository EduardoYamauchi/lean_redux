import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Whether [element] is the class [name] declared in package [package].
///
/// The check looks at the library the class comes from, so a class with the
/// same name in another package does not match.
bool isClassFrom(InterfaceElement element, String name, String package) {
  if (element.name != name) return false;
  final uri = element.library.uri;
  return uri.scheme == 'package' &&
      uri.pathSegments.isNotEmpty &&
      uri.pathSegments.first == package;
}

/// Whether [element] is the class [name] from package [package], or extends
/// or implements it, directly or indirectly.
bool isOrInheritsFrom(InterfaceElement element, String name, String package) {
  if (isClassFrom(element, name, package)) return true;
  return element.allSupertypes.any(
    (type) => isClassFrom(type.element, name, package),
  );
}

/// Whether [type] is lean_redux's `Store`, or a subclass of it such as
/// `MockStore`.
bool isLeanReduxStore(DartType? type) =>
    type is InterfaceType &&
    isOrInheritsFrom(type.element, 'Store', 'lean_redux');
