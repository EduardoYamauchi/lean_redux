# lean_redux DevTools extension

The lean_redux tab in Flutter DevTools. It lists every dispatched action with
its duration and error, and shows the state after each one, with the changes
highlighted.

It is a Flutter web app. It talks to the app through lean_redux's debug-only
bridge, `lib/src/devtools_bridge.dart`, which uses `dart:developer` and adds no
dependency to the app.

The bridge sends small events: an action started, an action ended (with its
error and the version of the state after it). The extension asks for a state
only when it shows one. The bridge describes what it can open itself (maps,
lists, `Diagnosticable` and `toJson`), and names every other object by its VM
service id, which the extension reads with `getObject` to show its fields.

The code is split so that most of it runs in plain widget tests:
`model.dart` (state trees and the diff), `controller.dart`, `view.dart`, and
`vm_reader.dart` (VM objects to state trees). Only `vm_connection.dart` needs a
real DevTools.

To build it into `extension/devtools/build`, where DevTools loads it from, run
from the repository root:

```bash
bash tool/build_devtools_extension.sh
```

To work on it without a real DevTools:

```bash
cd devtools_extension
flutter run -d chrome --dart-define=use_simulated_environment=true
```
