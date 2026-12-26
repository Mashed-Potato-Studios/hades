#!/bin/sh
# Builds Hades and opens it.
# Usage: scripts/run-app.sh [DATA_FOLDER]
# Without a folder, Hades keeps its data in ~/Library/Application Support/Hades.
set -eu
cd "$(dirname "$0")/.."
command -v blood >/dev/null || PATH="$HOME/.blood/bin:$PATH"
out="${TMPDIR:-/tmp}/hades-app-$(id -u)"
mkdir -p "$out"
chmod 700 "$out"
blood build hades.app.main.main --release -o "$out/hades"
exec "$out/hades" "$@"
