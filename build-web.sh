#!/usr/bin/env bash
# Re-exports the Godot project for web and packs it for the React wrapper.
# Usage: GODOT=/path/to/godot ./build-web.sh   (needs the 4.8 web export templates)
set -e
cd "$(dirname "$0")"
mkdir -p godot/build/web src/engine
touch godot/build/.gdignore
"${GODOT:-godot}" --headless --path godot --import
"${GODOT:-godot}" --headless --path godot --export-release Web build/web/godot.html
gzip -9 -n -c godot/build/web/godot.wasm > src/engine/godot.wasm.gz
gzip -9 -n -c godot/build/web/godot.pck > src/engine/godot.pck.gz
cp godot/build/web/godot.js src/engine/godot.engine.txt
cp godot/build/web/godot.audio.worklet.js src/engine/audio.worklet.txt
cp godot/build/web/godot.audio.position.worklet.js src/engine/position.worklet.txt
