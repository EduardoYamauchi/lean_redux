import 'package:flutter/material.dart';
import 'package:lean_redux/lean_redux.dart';

/// The smallest lean_redux app: a counter, and a fact about its number that
/// loads from a fake server. It shows a sync action, an async action, and the
/// loading and error states that `isWaiting` and `exceptionFor` give for free.
///
/// Run it with `flutter run -t lib/counter/main.dart`.
void main() => runApp(CounterApp(store: createCounterStore()));

Store<CounterState> createCounterStore({NumberFacts? facts}) =>
    Store<CounterState>(
      initialState: const CounterState(),
      // Actions reach the server through `env`, so tests can pass a fake.
      environment: facts ?? NumberFacts(),
    );

// ---- State ----------------------------------------------------------------

@immutable
class CounterState {
  const CounterState({this.counter = 0, this.fact = 'Tap + to count.'});

  final int counter;
  final String fact;

  CounterState copy({int? counter, String? fact}) =>
      CounterState(counter: counter ?? this.counter, fact: fact ?? this.fact);
}

// ---- Actions --------------------------------------------------------------

class IncrementAction extends ReduxAction<CounterState> {
  @override
  CounterState reduce() => state.copy(counter: state.counter + 1);
}

class LoadFactAction extends ReduxAction<CounterState> {
  NumberFacts get facts => env! as NumberFacts;

  /// The number this action loads a fact about.
  late final int number;

  @override
  Future<CounterState?> reduce() async {
    number = state.counter;
    final fact = await facts.about(number);

    // A newer load is on its way if the counter moved meanwhile, so this
    // fact is old news: keep the state as it is.
    return (state.counter == number) ? state.copy(fact: fact) : null;
  }

  // The view model shows this message under the number.
  @override
  Object? wrapError(Object error, StackTrace stackTrace) =>
      UserException('Could not load a fact about $number.');
}

// ---- Connector, factory, view model ---------------------------------------

class CounterApp extends StatelessWidget {
  const CounterApp({super.key, required this.store});

  final Store<CounterState> store;

  @override
  Widget build(BuildContext context) => StoreProvider<CounterState>(
    store: store,
    child: MaterialApp(
      title: 'lean_redux counter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0175C2)),
      home: const CounterConnector(),
    ),
  );
}

class CounterConnector extends StatelessWidget {
  const CounterConnector({super.key});

  @override
  Widget build(BuildContext context) => StoreConnector<CounterState, _Vm>(
    vm: _Factory.new,
    builder: (context, vm) => CounterPage(
      counter: vm.counter,
      fact: vm.fact,
      isLoading: vm.isLoading,
      error: vm.error,
      onIncrement: vm.onIncrement,
      onRetry: vm.onRetry,
    ),
  );
}

class _Factory extends VmFactory<CounterState, CounterConnector, _Vm> {
  @override
  _Vm fromStore() => _Vm(
    counter: state.counter,
    fact: state.fact,
    isLoading: isWaiting(LoadFactAction),
    error: exceptionFor(LoadFactAction)?.message,
    onIncrement: () {
      dispatch(IncrementAction());
      dispatch(LoadFactAction());
    },
    onRetry: () => dispatch(LoadFactAction()),
  );
}

class _Vm extends Vm {
  _Vm({
    required this.counter,
    required this.fact,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
    required this.onRetry,
  }) : super(equals: [counter, fact, isLoading, error]);

  final int counter;
  final String fact;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;
  final VoidCallback onRetry;
}

// ---- Dumb widget ----------------------------------------------------------

/// Shows the number, and the fact, a spinner or an error under it. It knows
/// nothing about the store.
class CounterPage extends StatelessWidget {
  const CounterPage({
    super.key,
    required this.counter,
    required this.fact,
    required this.isLoading,
    required this.error,
    required this.onIncrement,
    required this.onRetry,
  });

  final int counter;
  final String fact;
  final bool isLoading;
  final String? error;
  final VoidCallback onIncrement;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = this.error;
    return Scaffold(
      appBar: AppBar(title: const Text('Counter')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$counter', style: theme.textTheme.displayLarge),
              const SizedBox(height: 24),
              SizedBox(
                height: 96,
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : (error != null)
                    ? Column(
                        children: [
                          Text(
                            error,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          TextButton(
                            onPressed: onRetry,
                            child: const Text('Retry'),
                          ),
                        ],
                      )
                    : Text(
                        fact,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: onIncrement,
        child: const Icon(Icons.add, semanticLabel: 'Increment'),
      ),
    );
  }
}

// ---- Fake server ----------------------------------------------------------

/// A fake server with a fact for each number. It fails the first time it's
/// asked about a multiple of 5, so you can see the error and the retry.
class NumberFacts {
  NumberFacts({this.latency = const Duration(milliseconds: 600)});

  final Duration latency;
  final _failedOnce = <int>{};

  Future<String> about(int number) async {
    await Future<void>.delayed(latency);
    if (number % 5 == 0 && _failedOnce.add(number)) {
      throw StateError('The server failed on purpose.');
    }
    return _fact(number);
  }

  static String _fact(int n) {
    if (n == 1) return '1 is neither prime nor composite.';
    final root = _sqrt(n);
    if (root * root == n) return '$n is $root squared.';
    if (_isPrime(n)) return '$n is a prime number.';
    if (n == 6 || n == 28) return '$n is a perfect number.';
    return '$n is ${n.isEven ? 'even' : 'odd'}, and not prime.';
  }

  static int _sqrt(int n) {
    var r = 0;
    while ((r + 1) * (r + 1) <= n) {
      r++;
    }
    return r;
  }

  static bool _isPrime(int n) {
    if (n < 2) return false;
    for (var d = 2; d * d <= n; d++) {
      if (n % d == 0) return false;
    }
    return true;
  }
}
