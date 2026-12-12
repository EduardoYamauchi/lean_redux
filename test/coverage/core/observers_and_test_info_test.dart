import 'dart:async';
import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';
import 'package:lean_redux/testing.dart';

/// Runs [body] and returns the lines it printed.
List<String> _capturePrints(void Function() body) {
  final lines = <String>[];
  runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) => lines.add(line),
    ),
  );
  return lines;
}

void main() {
  group('ConsoleActionObserver', () {
    test('prints each action once, when it starts, in yellow', () {
      final store = Store<int>(
        initialState: 0,
        actionObservers: [ConsoleActionObserver<int>()],
      );

      final lines = _capturePrints(() => store.dispatchSync(_AddAction(1)));

      expect(store.state, 1);
      expect(lines, [
        '${ConsoleActionObserver.yellow}|${ConsoleActionObserver.italic} '
            'Action _AddAction${ConsoleActionObserver.reset}',
      ]);
    });

    test('the default color is green for WaitAction and NavigateAction', () {
      expect(
        ConsoleActionObserver.color(WaitAction<int>.add('flag')),
        ConsoleActionObserver.green,
      );
      expect(
        ConsoleActionObserver.color(NavigateAction<int>.pop()),
        ConsoleActionObserver.green,
      );
      expect(
        ConsoleActionObserver.color(_AddAction(1)),
        ConsoleActionObserver.yellow,
      );
    });

    test('prints WaitActions using their own toString', () {
      final store = Store<_CopyState>(
        initialState: _CopyState(Wait()),
        actionObservers: [ConsoleActionObserver<_CopyState>()],
      );

      final lines = _capturePrints(
        () => store.dispatchSync(WaitAction.add('flag')),
      );

      expect(lines.single, startsWith(ConsoleActionObserver.green));
      expect(lines.single, contains('WaitAction.add(flag: flag, ref: null)'));
    });
  });

  group('DefaultModelObserver', () {
    test('prints the model of every connector when no types are given', () {
      final observer = DefaultModelObserver<String>();

      final lines = _capturePrints(
        () => observer.observe(
          modelPrevious: 'a',
          modelCurrent: 'b',
          isDistinct: true,
          storeConnector: _connector(debug: null),
          reduceCount: 2,
          dispatchCount: 3,
        ),
      );

      expect(observer.previous, 'a');
      expect(observer.current, 'b');
      expect(lines, ['Model D:3 R:2 = Rebuild:true, , Model:b.']);
    });

    test('prints only the connectors whose debug object has a listed type', () {
      final observer = DefaultModelObserver<String>([_DebugA]);

      final listed = _capturePrints(
        () => observer.observe(
          modelPrevious: 'a',
          modelCurrent: 'b',
          isDistinct: false,
          storeConnector: _connector(debug: _DebugA()),
          reduceCount: 1,
          dispatchCount: 1,
        ),
      );
      expect(listed, [
        'Model D:1 R:1 = Rebuild:false, Connector:_DebugA, Model:b.',
      ]);

      final notListed = _capturePrints(
        () => observer.observe(
          modelPrevious: 'b',
          modelCurrent: 'c',
          isDistinct: null,
          storeConnector: _connector(debug: _DebugB()),
        ),
      );
      expect(notListed, isEmpty);
      // The models are still recorded, even when not printed.
      expect(observer.previous, 'b');
      expect(observer.current, 'c');

      final noDebug = _capturePrints(
        () => observer.observe(
          modelPrevious: 'c',
          modelCurrent: 'd',
          storeConnector: _connector(debug: null),
        ),
      );
      expect(noDebug, isEmpty);
    });
  });

  group('TestInfo.type', () {
    TestInfo<int> infoFor(ReduxAction<int>? action) => TestInfo<int>(
      0,
      true,
      action,
      null,
      null,
      1,
      1,
      Queue<UserException>(),
    );

    test('removes the generic type of the built-in generic actions', () {
      expect(infoFor(UserExceptionAction<int>('x')).type, UserExceptionAction);
      expect(infoFor(WaitAction<int>.add('flag')).type, WaitAction);
      expect(infoFor(NavigateAction<int>.pop()).type, NavigateAction);
      expect(infoFor(PersistAction<int>()).type, PersistAction);
    });

    test('returns the runtime type of subclasses and other actions', () {
      expect(infoFor(_MyUserExceptionAction()).type, _MyUserExceptionAction);
      expect(infoFor(_MyWaitAction()).type, _MyWaitAction);
      expect(infoFor(_MyNavigateAction()).type, _MyNavigateAction);
      expect(infoFor(_MyPersistAction()).type, _MyPersistAction);
      expect(infoFor(_AddAction(1)).type, _AddAction);
    });

    test('toString shows the counts, the action and INI/END', () {
      final info = TestInfo<int>(
        5,
        false,
        _AddAction(1),
        null,
        null,
        3,
        2,
        Queue<UserException>(),
      );
      expect(info.toString(), 'D:3 R:2 = Action _AddAction END\n');
      expect(info.isEND, isTrue);
      expect(info.isINI, isFalse);
    });
  });

  group('StoreException', () {
    test('equality and hashCode depend on the message', () {
      final a = StoreException('message');
      final b = StoreException('message');
      final c = StoreException('other');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect({a, b, c}, hasLength(2));
      expect(a.toString(), 'message');
    });
  });
}

StoreConnector<int, String> _connector({required Object? debug}) =>
    StoreConnector<int, String>(
      debug: debug,
      converter: (store) => '${store.state}',
      builder: (context, model) => const SizedBox(),
    );

class _DebugA {}

class _DebugB {}

class _AddAction extends ReduxAction<int> {
  _AddAction(this.amount);

  final int amount;

  @override
  int reduce() => state + amount;
}

class _CopyState {
  _CopyState(this.wait);

  final Wait wait;

  _CopyState copy({Wait? wait}) => _CopyState(wait ?? this.wait);
}

class _MyUserExceptionAction extends UserExceptionAction<int> {
  _MyUserExceptionAction() : super('x');
}

class _MyWaitAction extends WaitAction<int> {
  _MyWaitAction() : super.add('flag');
}

class _MyNavigateAction extends NavigateAction<int> {
  _MyNavigateAction() : super.pop();
}

class _MyPersistAction extends PersistAction<int> {}
