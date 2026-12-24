#!/bin/sh
# Draws gallery scenes to pictures, without opening a window: scripts/shots.sh OUT_FOLDER SCENE...
set -eu
out="$1"
shift
mkdir -p "$out"
blood build hades.app.gallery.main -o "$out/gallery"
for scene in "$@"; do "$out/gallery" "$scene" --headless-render "$out/$scene.png" --frames 60 >/dev/null & done
wait
