#!/usr/bin/env bash
# Renders the screens listed in test/render_screens_test.dart to PNGs in build/screenshots/.
# Pass a name to render only matching screens, e.g. tool/render_screens.sh signup
set -euo pipefail

cd "$(dirname "$0")/.."

# Use flutter from PATH, or the usual install location
if ! command -v flutter >/dev/null; then
  export PATH="$HOME/development/flutter/bin:$PATH"
fi

out="$PWD/build/screenshots"
# A full run starts fresh, so renders of removed screens don't linger
if [ -z "${1:-}" ]; then
  rm -rf "$out"
fi
mkdir -p "$out"

flutter test test/render_screens_test.dart --update-goldens --dart-define=RENDER_OUT="$out" \
  ${1:+--plain-name "$1"}

ls "$out"/*.png
