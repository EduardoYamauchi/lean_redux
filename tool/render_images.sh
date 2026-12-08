#!/usr/bin/env bash
# Renders the README images in doc/images from their HTML sources in
# doc/images/src, at 2x, with Chrome headless. Run from the repository root.
set -euo pipefail

chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"

render() {
  local name="$1" size="$2"
  "$chrome" --headless=new --disable-gpu --hide-scrollbars \
    --force-device-scale-factor=2 --default-background-color=00000000 \
    --window-size="$size" --screenshot="$PWD/doc/images/$name.png" \
    "file://$PWD/doc/images/src/$name.html" 2>/dev/null
}

render header 1280,420
render state_flow 1280,560
render license_badge 78,20
