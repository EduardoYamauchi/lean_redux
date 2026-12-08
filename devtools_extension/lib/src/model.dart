/// The data the extension shows, built from the messages of lean_redux's
/// DevTools bridge (`lib/src/devtools_bridge.dart` in lean_redux).
library;

/// The bridge protocol this extension understands.
const int supportedProtocol = 1;

/// One node of a state tree.
class StateNode {
  StateNode({
    required this.name,
    required this.type,
    required this.value,
    required this.children,
    this.objectId,
  });

  /// Reads a node the bridge sent: `n` name, `t` type, `v` value, `c` children
  /// and `o` VM service object id.
  factory StateNode.fromJson(Map<String, Object?> json) => StateNode(
    name: json['n'] as String?,
    type: json['t'] as String? ?? '',
    value: json['v'] as String? ?? '',
    objectId: json['o'] as String?,
    children: [
      for (final child in (json['c'] as List?) ?? const [])
        StateNode.fromJson((child as Map).cast<String, Object?>()),
    ],
  );

  final String? name;
  final String type;

  /// A short description. [readObjects] may fill it in.
  String value;

  /// The children. [readObjects] fills them in for an object the bridge could
  /// not open itself.
  List<StateNode> children;

  /// The VM service id of an object whose fields are not read yet.
  String? objectId;

  /// The paths of every node below this one and this one, as used by
  /// [changedPaths].
  static String childPath(String parent, StateNode child, int index) =>
      '$parent/${child.name ?? '#$index'}';
}

/// The paths of the nodes of [after] that are new or differ from [before].
/// A changed node also marks its ancestors, so the tree can lead to it.
Set<String> changedPaths(StateNode? before, StateNode after) {
  final changed = <String>{};

  bool visit(StateNode? old, StateNode node, String path) {
    var differs =
        old == null || old.type != node.type || old.value != node.value;
    final oldChildren = <String, StateNode>{
      if (old != null)
        for (var i = 0; i < old.children.length; i++)
          StateNode.childPath(path, old.children[i], i): old.children[i],
    };
    for (var i = 0; i < node.children.length; i++) {
      final child = node.children[i];
      final childPath = StateNode.childPath(path, child, i);
      if (visit(oldChildren.remove(childPath), child, childPath)) {
        differs = true;
      }
    }
    // A removed entry changes its parent.
    if (oldChildren.isNotEmpty) differs = true;
    if (differs) changed.add(path);
    return differs;
  }

  visit(before, after, '');
  return changed;
}

/// Reads one object: its description and its children, each child with its own
/// object id when it can be opened in turn. Null when it cannot be read.
typedef ObjectReader = Future<StateNode?> Function(String objectId);

/// Opens the nodes of [root] that have an object id, level by level, until the
/// tree has [maxNodes] nodes or is [maxDepth] deep. A node that cannot be read
/// stays as it is.
Future<void> readObjects(
  StateNode root,
  ObjectReader read, {
  int maxNodes = 2000,
  int maxDepth = 10,
}) async {
  var budget = maxNodes;
  var level = <(StateNode, int)>[];
  void collect(StateNode node, int depth) {
    budget--;
    if (node.objectId != null && node.children.isEmpty) {
      if (depth < maxDepth) level.add((node, depth));
      return;
    }
    for (final child in node.children) {
      collect(child, depth + 1);
    }
  }

  collect(root, 0);
  while (level.isNotEmpty && budget > 0) {
    final batch = level;
    level = [];
    final results = await Future.wait([
      for (final (node, _) in batch) _readOrNull(read, node.objectId!),
    ]);
    for (var i = 0; i < batch.length && budget > 0; i++) {
      final (node, depth) = batch[i];
      final result = results[i];
      if (result == null) continue;
      node.objectId = null;
      if (node.value.isEmpty) node.value = result.value;
      var children = result.children;
      if (children.length > budget) {
        children = [
          ...children.take(budget),
          StateNode(
            name: null,
            type: '…',
            value: '${children.length - budget} more not shown',
            children: const [],
          ),
        ];
      }
      node.children = children;
      budget -= children.length;
      for (final child in children) {
        if (child.objectId != null && depth + 1 < maxDepth) {
          level.add((child, depth + 1));
        }
      }
    }
  }
}

Future<StateNode?> _readOrNull(ObjectReader read, String id) async {
  try {
    return await read(id);
  } catch (_) {
    return null;
  }
}

enum ActionStatus { running, done, failed }

/// One dispatched action.
class ActionRecord {
  ActionRecord({
    required this.seq,
    required this.store,
    required this.action,
    required this.text,
    required this.started,
  });

  final int? seq;
  final int? store;
  final String action;
  final String text;

  /// When it started, or null when it started before the extension connected.
  final DateTime? started;
  DateTime? ended;
  String? error;
  bool userException = false;
  bool swallowed = false;
  bool stateChanged = false;

  /// The version of the state after this action, which the app keeps for a
  /// while. Null when the app restarted since, or it is still running.
  int? version;

  /// The state after this action, once the extension read it.
  StateNode? state;

  /// The state before it, to show what changed. Null when the action kept the
  /// state, or the app no longer has it.
  StateNode? stateBefore;

  /// False when the app no longer had this state when asked for it.
  bool kept = true;

  ActionStatus get status => ended == null
      ? ActionStatus.running
      : (error != null && !swallowed)
      ? ActionStatus.failed
      : ActionStatus.done;

  Duration? get duration =>
      (started == null || ended == null) ? null : ended!.difference(started!);
}

/// Formats a duration the way the action list shows it.
String formatDuration(Duration? duration) {
  if (duration == null) return '';
  final micros = duration.inMicroseconds;
  if (micros < 1000) return '${(micros / 1000).toStringAsFixed(2)} ms';
  if (micros < 1000000) return '${(micros / 1000).toStringAsFixed(1)} ms';
  return '${(micros / 1000000).toStringAsFixed(2)} s';
}

/// Formats the time of day of [time], with milliseconds.
String formatTime(DateTime? time) {
  if (time == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}'
      '.${time.millisecond.toString().padLeft(3, '0')}';
}
