#!/usr/bin/env bash
# Builds the DevTools extension in devtools_extension/ into extension/devtools/build,
# where DevTools loads it from, and checks the result with the devtools_extensions
# validator. Run from the repository root.
#
# It runs the same `flutter build web` as `devtools_extensions build_and_copy`,
# except that it keeps icon tree shaking on, then leaves out the files a dart2js
# build with the CanvasKit renderer never loads: the skwasm and wimp renderers
# (WebAssembly builds only), the opt-in experimental_webparagraph variant, and the
# .symbols debug files. That takes the build from 44 MB to 18 MB.
set -euo pipefail

root="$PWD"
out="$root/extension/devtools/build"

cd "$root/devtools_extension"
flutter pub get
flutter build web --release --pwa-strategy=offline-first

rm -rf "$out"
cp -R build/web "$out"
rm -rf "$out/canvaskit/experimental_webparagraph"
rm -f "$out"/canvaskit/skwasm* "$out"/canvaskit/wimp* \
  "$out"/canvaskit/*.symbols "$out"/canvaskit/chromium/*.symbols

dart run devtools_extensions validate --package="$root"
du -sh "$out"
