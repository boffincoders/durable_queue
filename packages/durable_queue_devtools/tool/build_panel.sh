#!/usr/bin/env bash
# Builds the panel into extension/devtools/build, where DevTools looks for
# it. Run before publishing, and to try a change in DevTools.
set -euo pipefail
cd "$(dirname "$0")/../panel"
flutter pub get
# Everything comes from the package, so the panel also works offline.
flutter build web --release --no-web-resources-cdn --no-tree-shake-icons
out=../extension/devtools/build
rm -rf "$out"
cp -R build/web "$out"
# Not used by this build: other renderers, and symbols for debugging.
rm -rf "$out"/canvaskit/skwasm* "$out"/canvaskit/wimp* "$out"/canvaskit/experimental* "$out"/canvaskit/webparagraph
find "$out" -name '*.symbols' -delete
find "$out" -name '.last_build_id' -delete
dart run devtools_extensions validate --package=..
du -sh "$out"
