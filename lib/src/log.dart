// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// Based upon packages redux by Brian Egan, and flutter_redux by Brian Egan and John Ryan.
// Uses code from package equatable by Felix Angelov.
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

import 'dart:developer' as developer;

import 'package:lean_redux/lean_redux.dart';

/// Logs every dispatched action.
///
/// By default ([Log.new]) messages go to `dart:developer`'s `log`, which shows up
/// in DevTools' Logging view but not in the console. Use [Log.printer] to print
/// to the console, or pass your own [output] to send messages anywhere else.
///
/// Example: print actions to the console as they are dispatched:
///
///     var store = Store(
///       initialState: 0,
///       actionObservers: [Log.printer()]);
///
/// Example: forward messages to your own logger:
///
///     final log = Log(output: (message) => myLogger.info(message));
///
class Log<St> implements ActionObserver<St> {
  //
  /// Receives each formatted message.
  final void Function(String message) output;

  /// A function that formats the String for printing
  final MessageFormatter<St> formatter;

  /// Logs actions with [output]. If [output] is not given, logs to
  /// `dart:developer` under the name `lean_redux`.
  Log({
    void Function(String message)? output,
    this.formatter = singleLineFormatter,
  }) : output = output ?? _developerLog;

  /// Logs actions to the console.
  factory Log.printer({MessageFormatter<St> formatter = singleLineFormatter}) =>
      Log(output: print, formatter: formatter);

  static void _developerLog(String message) =>
      developer.log(message, name: 'lean_redux');

  /// A very simple formatter that writes only the action.
  static String verySimpleFormatter(
    dynamic state,
    ReduxAction action,
    bool ini,
    int dispatchCount,
    DateTime timestamp,
  ) => "$action ${ini ? 'INI' : 'END'}";

  /// A simple formatter that puts all data on one line.
  static String singleLineFormatter(
    dynamic state,
    ReduxAction action,
    bool? ini,
    int dispatchCount,
    DateTime timestamp,
  ) {
    return "{$action, St: $state, ts: ${DateTime.now()}}";
  }

  /// A formatter that puts each attribute on it's own line.
  static String multiLineFormatter(
    dynamic state,
    ReduxAction action,
    bool ini,
    int dispatchCount,
    DateTime timestamp,
  ) {
    return "{\n"
        "  $dispatchCount) $action,\n"
        "  St: $state,\n"
        "  Timestamp: ${DateTime.now()}\n"
        "}";
  }

  @override
  void observe(ReduxAction<St> action, int dispatchCount, {required bool ini}) {
    output(formatter(null, action, ini, dispatchCount, DateTime.now()));
  }
}

//

/// A function that formats the message that will be logged:
///
///   final log = Log(formatter: onlyLogActionFormatter);
///   var store = new Store(initialState: 0, actionObservers:[log], stateObservers: [...]);
///
typedef MessageFormatter<St> =
    String Function(
      St? state,
      ReduxAction<St> action,
      bool ini,
      int dispatchCount,
      DateTime timestamp,
    );
