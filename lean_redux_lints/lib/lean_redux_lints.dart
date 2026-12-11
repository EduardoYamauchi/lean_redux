/// The lean_redux analyzer rules, for code that wants to register them itself,
/// such as another analyzer plugin.
///
/// Apps don't import this library. They enable the plugin in
/// `analysis_options.yaml`, as the README shows.
library;

export 'main.dart' show LeanReduxLintsPlugin;
export 'src/action_name_suffix.dart' show ActionNameSuffix;
export 'src/avoid_store_in_widgets.dart' show AvoidStoreInWidgets;
