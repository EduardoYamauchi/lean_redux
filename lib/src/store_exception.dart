// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg

/// General internal exception for lean_redux.
class StoreException implements Exception {
  final String msg;

  StoreException(this.msg);

  @override
  String toString() => msg;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoreException && //
          runtimeType == other.runtimeType &&
          msg == other.msg;

  @override
  int get hashCode => msg.hashCode;
}
