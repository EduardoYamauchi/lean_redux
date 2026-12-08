import 'package:flutter/foundation.dart';

/// One task. Immutable: change it with [copy].
@immutable
class Todo {
  const Todo({required this.id, required this.title, this.done = false});

  final int id;
  final String title;
  final bool done;

  Todo copy({String? title, bool? done}) =>
      Todo(id: id, title: title ?? this.title, done: done ?? this.done);

  Map<String, Object?> toJson() => {'id': id, 'title': title, 'done': done};

  static Todo fromJson(Map<String, Object?> json) => Todo(
    id: json['id']! as int,
    title: json['title']! as String,
    done: json['done']! as bool,
  );

  @override
  bool operator ==(Object other) =>
      other is Todo &&
      other.id == id &&
      other.title == title &&
      other.done == done;

  @override
  int get hashCode => Object.hash(id, title, done);

  @override
  String toString() => 'Todo($id, $title${done ? ', done' : ''})';
}
