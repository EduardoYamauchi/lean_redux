// Measures how long one state update takes in each library, with one listener
// attached. Both entry points run this code:
//
// - `flutter test test/dispatch_benchmark_test.dart` runs it in JIT mode, with
//   asserts on, like a debug build.
// - `lib/main.dart`, built with `tool/run_aot_benchmark.sh`, runs it compiled
//   ahead of time in release mode, like the app your users run.
//
// The timed loop runs in the root zone, like app code does. The test zone adds
// about 2 µs to every await, which would hide the libraries behind the test
// runner.
import 'dart:async';

import 'package:async_redux/async_redux.dart' as async_redux;
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:lean_redux/lean_redux.dart' as lean;
import 'package:redux/redux.dart' as redux;
import 'package:riverpod/riverpod.dart';

const updates = 100000;
const rounds = 7;

// ---- lean_redux -----------------------------------------------------------

class IncrementAction extends lean.ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class IncrementAsyncAction extends lean.ReduxAction<int> {
  @override
  Future<int> reduce() async {
    await Future<void>.value();
    return state + 1;
  }
}

// ---- async_redux ----------------------------------------------------------

class AsyncReduxIncrementAction extends async_redux.ReduxAction<int> {
  @override
  int reduce() => state + 1;
}

class AsyncReduxIncrementAsyncAction extends async_redux.ReduxAction<int> {
  @override
  Future<int> reduce() async {
    await Future<void>.value();
    return state + 1;
  }
}

// ---- redux ----------------------------------------------------------------

class ReduxIncrement {}

int reduxReducer(int state, dynamic action) =>
    action is ReduxIncrement ? state + 1 : state;

// ---- bloc -----------------------------------------------------------------

class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);

  void increment() => emit(state + 1);

  Future<void> incrementAsync() async {
    await Future<void>.value();
    emit(state + 1);
  }
}

// ---- riverpod -------------------------------------------------------------

class Counter extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state++;

  Future<void> incrementAsync() async {
    await Future<void>.value();
    state++;
  }
}

final counterProvider = NotifierProvider<Counter, int>(Counter.new);

// ---- harness --------------------------------------------------------------

typedef Bench = ({
  Future<void> Function() setUp,
  FutureOr<void> Function() update,
  int Function() read,
  Future<void> Function() tearDown,
});

Future<double> measure(Bench Function() create, {required int count}) =>
    Zone.root.run(() => _measure(create, count: count));

Future<double> _measure(Bench Function() create, {required int count}) async {
  final samples = <double>[];
  for (var round = 0; round < rounds + 1; round++) {
    final bench = create();
    await bench.setUp();
    final watch = Stopwatch()..start();
    for (var i = 0; i < count; i++) {
      final result = bench.update();
      if (result is Future) await result;
    }
    watch.stop();
    // `expect` only works inside the test zone.
    if (bench.read() != count) {
      throw StateError('Expected $count updates, got ${bench.read()}.');
    }
    await bench.tearDown();
    // The first round only warms up the JIT.
    if (round > 0) samples.add(watch.elapsedMicroseconds * 1000 / count);
  }
  samples.sort();
  return samples[samples.length ~/ 2];
}

Bench leanRedux({required bool async}) {
  final store = lean.Store<int>(initialState: 0);
  late StreamSubscription<int> sub;
  return (
    setUp: () async => sub = store.onChange.listen((_) {}),
    update: async
        ? () => store.dispatchAndWait(IncrementAsyncAction())
        : () => store.dispatch(IncrementAction()),
    read: () => store.state,
    tearDown: () => sub.cancel(),
  );
}

Bench asyncReduxBench({required bool async}) {
  final store = async_redux.Store<int>(initialState: 0);
  late StreamSubscription<int> sub;
  return (
    setUp: () async => sub = store.onChange.listen((_) {}),
    update: async
        ? () => store.dispatchAndWait(AsyncReduxIncrementAsyncAction())
        : () => store.dispatch(AsyncReduxIncrementAction()),
    read: () => store.state,
    tearDown: () => sub.cancel(),
  );
}

Bench reduxBench({required bool async}) {
  final store = redux.Store<int>(reduxReducer, initialState: 0);
  late StreamSubscription<int> sub;
  return (
    setUp: () async => sub = store.onChange.listen((_) {}),
    update: async
        ? () async {
            await Future<void>.value();
            store.dispatch(ReduxIncrement());
          }
        : () => store.dispatch(ReduxIncrement()),
    read: () => store.state,
    tearDown: () async {
      await sub.cancel();
      await store.teardown();
    },
  );
}

Bench blocBench({required bool async}) {
  final cubit = CounterCubit();
  late StreamSubscription<int> sub;
  return (
    setUp: () async => sub = cubit.stream.listen((_) {}),
    update: async ? cubit.incrementAsync : cubit.increment,
    read: () => cubit.state,
    tearDown: () async {
      await sub.cancel();
      await cubit.close();
    },
  );
}

Bench riverpodBench({required bool async}) {
  final container = ProviderContainer();
  late Counter counter;
  return (
    setUp: () async {
      container.listen(counterProvider, (_, __) {});
      counter = container.read(counterProvider.notifier);
    },
    update: async ? () => counter.incrementAsync() : () => counter.increment(),
    read: () => container.read(counterProvider),
    tearDown: () async => container.dispose(),
  );
}

Bench valueNotifierBench({required bool async}) {
  final notifier = ValueNotifier<int>(0);
  void listener() {}
  return (
    setUp: () async => notifier.addListener(listener),
    update: async
        ? () async {
            await Future<void>.value();
            notifier.value++;
          }
        : () => notifier.value++,
    read: () => notifier.value,
    tearDown: () async => notifier.dispose(),
  );
}

/// A frame at 120 FPS lasts 8.3 ms.
const frameNs = 1e9 / 120;

String time(double ns) => ns < 1000
    ? '${ns.toStringAsFixed(0)} ns'
    : '${(ns / 1000).toStringAsFixed(1)} µs';

/// How many updates run in one second, rounded down to 2 significant digits.
String perSecond(double ns) => _round(1e9 ~/ ns);

/// How many updates fit in one 120 FPS frame, rounded down to 2 significant
/// digits.
String perFrame(double ns) => _round(frameNs ~/ ns);

String _round(int n) {
  final digits = n.toString().length;
  final unit = digits > 2 ? int.parse('1'.padRight(digits - 1, '0')) : 1;
  final rounded = n ~/ unit * unit;
  return rounded.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
}

/// Runs every library and returns the results as a Markdown table.
Future<String> runDispatchBenchmark() async {
  final libraries = <String, Bench Function({required bool async})>{
    'lean_redux': leanRedux,
    'async_redux': asyncReduxBench,
    'redux': reduxBench,
    'bloc (Cubit)': blocBench,
    'riverpod (Notifier)': riverpodBench,
    'ValueNotifier': valueNotifierBench,
  };

  final rows = <String>[];
  for (final MapEntry(key: name, value: create) in libraries.entries) {
    final sync = await measure(() => create(async: false), count: updates);
    final async = await measure(
      () => create(async: true),
      count: updates ~/ 10,
    );
    rows.add(
      '| $name | ${time(sync)} | ${perSecond(sync)} | ${perFrame(sync)} '
      '| ${time(async)} | ${perSecond(async)} | ${perFrame(async)} |',
    );
  }
  return [
    '| Library | Sync update | Sync per second | Sync per frame '
        '| Async update | Async per second | Async per frame |',
    '|---|---|---|---|---|---|---|',
    ...rows,
  ].join('\n');
}
