/// The entry point of the lean_redux_lints analyzer plugin.
///
/// The Dart analysis server loads this library and reads the top-level
/// [plugin] variable. Apps don't import it: they enable the plugin in
/// `analysis_options.yaml`.
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/action_name_suffix.dart';
import 'src/avoid_store_in_widgets.dart';

/// The plugin instance the analysis server looks for.
final plugin = LeanReduxLintsPlugin();

/// Registers the lean_redux rules with the analysis server.
///
/// Both rules are warning rules, so they are on as soon as the plugin is
/// enabled.
class LeanReduxLintsPlugin extends Plugin {
  /// Creates the plugin. The analysis server uses [plugin] instead.
  LeanReduxLintsPlugin();

  @override
  String get name => 'lean_redux_lints';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerWarningRule(ActionNameSuffix())
      ..registerWarningRule(AvoidStoreInWidgets());
  }
}
