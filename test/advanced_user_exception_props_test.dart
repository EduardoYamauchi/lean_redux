import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  test('Props are compared by value.', () {
    final a = const UserException('x').addProps({'a': 1, 'b': 2});
    final b = const UserException('x').addProps({'b': 2, 'a': 1});
    final c = const UserException('x').addProps({'a': 1, 'b': 3});

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
  });

  test('Props returned by addProps cannot be modified.', () {
    final exception =
        const UserException('x').addProps({'a': 1}) as AdvancedUserException;

    expect(() => exception.props['b'] = 2, throwsUnsupportedError);
  });

  test('addProps does not change the original map.', () {
    final original = {'a': 1};
    final exception =
        const UserException('x').addProps(original).addProps({'b': 2})
            as AdvancedUserException;

    expect(exception.props, {'a': 1, 'b': 2});
    expect(original, {'a': 1});
  });
}
