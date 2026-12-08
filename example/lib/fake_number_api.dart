/// Stands in for a web API, so the examples run offline and need no package
/// besides lean_redux. Each call takes about a second, like a slow network.
library;

/// A short text about [number].
Future<String> fetchNumberFact(int number) =>
    Future.delayed(const Duration(seconds: 1), () => numberFact(number));

/// Texts about every number from [from] to [to], inclusive.
Future<List<String>> fetchNumberFacts(int from, int to) => Future.delayed(
  const Duration(seconds: 1),
  () => [for (var n = from; n <= to; n++) numberFact(n)],
);

String numberFact(int number) {
  final parity = number.isEven ? 'even' : 'odd';
  return '$number is an $parity number, and its square is ${number * number}.';
}
