#!/usr/bin/env bash
# Builds the dispatch benchmark as a macOS release app, compiled ahead of time
# like the app your users run, then runs it and prints the results.
#
#   benchmark/tool/run_aot_benchmark.sh
#
# Needs a Mac with Apple silicon and Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build macos --release
build/macos/Build/Products/Release/lean_redux_benchmark.app/Contents/MacOS/lean_redux_benchmark
