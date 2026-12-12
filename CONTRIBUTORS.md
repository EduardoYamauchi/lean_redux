# Contributors

## Where this code comes from

lean_redux is based on [async_redux](https://github.com/marcglasberg/async_redux) by
[Marcelo Glasberg](https://github.com/marcglasberg), starting from its version 25.4.0.
It keeps the same design and the same action lifecycle, with no third-party
dependencies and a faster dispatch. Most of the code, and the ideas behind it, are
Marcelo's work and that of the people below.

async_redux was itself based on the original [redux](https://pub.dev/packages/redux) and
[flutter_redux](https://pub.dev/packages/flutter_redux) by Brian Egan and John Ryan,
and uses code from
[equatable](https://pub.dev/packages/equatable) by Felix Angelov. `UserException` comes from
[async_redux_core](https://pub.dev/packages/async_redux_core), also by Marcelo Glasberg. Their licenses are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## People

Contributors to async_redux up to 25.4.0, as they appear in its git history:

Marcelo Glasberg, Matthew Jaoudi, Peter Leibiger, Dani, Andrzej Przedecki, David Wimmer,
GiuseppeFn, Paris Holley, Tobias Marschall, Artem Abramov, Cedric Gestes, Dave Brophy,
darkCavalier11, Eduardo A. Yamauchi, João Matos, Marcos Gonzalez Sierra, Mário Feroldi
and Samuel Wrenn.

lean_redux is maintained by [Eduardo A. Yamauchi](https://github.com/EduardoYamauchi).

## Changes from async_redux 25.4.0

If you are moving an app from async_redux 25.4.0, these are the differences.

**Speed.** The action lifecycle is the same: `before`, `reduce`, `after`, `wrapReduce`,
error handling, observers, `isWaiting` and `isFailed` run in the same order. The store
works out once per action type whether the action is sync or async, skips work nobody
is waiting for, and chains the futures of async actions by hand. See the README
benchmarks.

**Dependencies.** Only `flutter` and `meta`. The runtime packages went from 52 to 7, and
those 7 come with the Flutter SDK.

**One way to use it.** Widgets get data and callbacks from a view model built by a
`VmFactory` in a `StoreConnector`, and only actions change the state. The `BuildContext`
extensions (`context.dispatch`, `context.state`, `context.isWaiting` and the rest) and
the static methods of `StoreProvider` (`StoreProvider.dispatch`, `StoreProvider.state`,
`backdoorInheritedWidget`, `backdoorStaticGlobal` and the rest) were removed. Move that
code into the `fromStore` of a `VmFactory`. `Store.defineState` is only for tests now.

**Action names.** Every action class name must end with `Action`, like
`IncrementAction`. In debug mode, `dispatch` fails with an `AssertionError` that names
the class to rename.

**Dart and Flutter.** Requires Dart 3.10 and Flutter 3.38.1 or newer.

**Internet checks.** `CheckInternet`, `NoDialog`, `AbortWhenNoInternet` and
`UnlimitedRetryCheckInternet` no longer use `connectivity_plus`. They call
`Store.internetChecker`. The mixins' `checkConnectivity()` became `hasInternet()`, which
returns a `bool`, and `connectionException()` no longer takes an argument.

**Local persistence.** `LocalPersist` and `LocalJsonPersist` no longer use
`path_provider`, `file` or `path`. Call `LocalPersist.setBaseDirectory` at startup. The
`useAppDocumentsDir`, `useAppCacheDir`, `useAppDownloadsDir`, `useCustomBaseDirectory`,
`setFileSystem` and `appDocDir` members were removed.

**UserException.** It lives in this package now. Translations use
`UserException.translateCode` and `UserException.defaultJoinString` instead of
`i18n_extension_core`, so `setLocale` and `codeTranslations` were removed. It no longer
implements Serverpod's `SerializableException`, but `toJson` and `fromJson` remain.

**Smaller changes.** `AdvancedUserException.props` is an unmodifiable `Map` instead of an
`IMap`. `Log` takes an `output` function instead of a `Logger`.
`Store.immutableCollectionEquality` was removed.

**Deprecated APIs.** Everything 25.4.0 marked as deprecated is gone: `dispatchAsync`
(use `dispatchAndWait`), the store's `wrapError` and the `WrapError` class (use
`globalWrapError`), `ActionStatus.isBeforeDone`, `isReduceDone` and `isAfterDone` (use
`hasFinishedMethodBefore`, `hasFinishedMethodReduce` and `hasFinishedMethodAfter`),
`isFinished` (use `isCompletedOk`), and `widget` in view models (use `connector`).

**Fixes.** `ConnectionException` without a host now says "There is no Internet", and its
`noDialog` getter turns the dialog off. `LocalPersist` and `LocalJsonPersist` return
`null`, `false` or `0` as documented when the file disappears during a call, instead of
throwing. `LocalPersist.maxJsonSize` is now 65535, because the 2-byte size header
cannot hold 65536: an object of exactly 65536 bytes used to be written corrupted. The
vendored `WeakMap.get` no longer throws for a missing key when the value type is not
nullable, and `getOrThrow` throws for a missing key as documented.

Raising test coverage to 99% found more bugs from 25.4.0, all fixed with tests:

- `exceptionFor` and `isFailed` only looked at the first type of a list, threw a
  `TypeError` for an invalid item, and did not accept an action.
- `WaitAction` with a `delay` never changed the state.
- `DevelopmentErrorObserver` failed with a typed store, so errors never reached the queue.
- `UserExceptionAction` dropped its `onOk` and `onCancel` callbacks.
- `Event.consumeFrom` never reached the second event for events without a type.
- `StoreConnector` with a `converter` rebuilt from a state `shouldUpdateModel` rejected.
- `PersistorPrinterDecorator` printed the text `newState` instead of the state.

The docs of `WrapReduce`, `showCupertinoDialogSuper` and `TestInfo.processedError`
described behavior the code never had. They now match the code, which was kept.

**Known issue.** In `OptimisticUpdate`, when the save fails and `reloadValue` is
implemented, the rollback overwrites the reloaded value. This comes from 25.4.0 and is
documented by a skipped test in `test/optimistic_update_mixin_test.dart`.

## How to contribute

1. Open an issue first for anything bigger than a small fix, so we can agree on the
   approach.
2. Branch from `dev` and open the pull request against `dev`. `main` only holds what
   shipped as a stable version.
3. Keep the dependency rule: no new packages. If you need something, write it with the
   Dart SDK, or vendor it with its license in `lib/src/vendor` and THIRD_PARTY_NOTICES.md.
4. Add tests. CI fails if line coverage drops below its current floor.
5. Before opening the pull request, run:

   ```bash
   dart format $(git ls-files 'lib/*.dart' 'test/*.dart' 'tool/*.dart')
   flutter analyze --fatal-infos --fatal-warnings
   flutter test
   flutter pub deps --json | dart run tool/check_dependencies.dart
   ```

6. If you change an example in the README, change `test/readme_example_test.dart` too.

All code, comments, docs and commit messages are in English.

## Development

```bash
flutter pub get
flutter analyze --fatal-infos --fatal-warnings
flutter test
flutter pub deps --json | dart run tool/check_dependencies.dart
```

CI runs these on Linux, macOS and Windows, on the oldest supported Flutter (3.38.1, with Dart 3.10), on
3.44 and on the latest stable, plus the web tests in Chrome, the coverage floor and the benchmarks.

Work happens on `dev`, and pull requests go there too. `main` moves only when a stable
version ships.

To publish a dev version, set `version` in `pubspec.yaml` to the next version with a
`-dev.N` suffix, add its entry to `CHANGELOG.md`, and tag that commit on `dev`:

```bash
git tag v3.1.0-dev.1 && git push origin v3.1.0-dev.1
```

To publish a stable version, drop the suffix on `dev` and write the entry for the whole
version. Merge `dev` into `main` through a pull request with a merge commit (a squash
would leave the two branches with different histories). Then tag `main` and bring `dev`
up to it:

```bash
git checkout main && git pull && git tag v3.1.0 && git push origin v3.1.0
git checkout dev && git merge --ff-only main && git push origin dev
```

The images in `doc/images` are rendered from the HTML in `doc/images/src` with
`tool/render_images.sh`. The numbers in `benchmark.png` and the README Speed table come
from `benchmark/tool/run_aot_benchmark.sh`, run on an idle Mac on AC power.

The DevTools extension lives in [`devtools_extension`](devtools_extension). Its build is
not in git. To try it in a local app, build it into `extension/devtools/build`:

```bash
bash tool/build_devtools_extension.sh
```

The [publish workflow](.github/workflows/publish.yml) checks that the tag matches
`pubspec.yaml` and sits on the right branch (`main` for stable, `dev` for dev), builds
the extension and publishes to pub.dev, so the provenance covers the extension too. It
holds no secret: pub.dev trusts a short-lived GitHub token that only this repository can
get for a version tag.
