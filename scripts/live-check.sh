#!/bin/sh
# Runs one small task with a real model, in a scratch repository. This uses your API credit.
# Usage: scripts/live-check.sh claude|openai BASE_URL MODEL
# It asks for the key, or reads it from standard input. The key is not saved.
set -eu
[ $# -eq 3 ] || { sed -n '3,4p' "$0"; exit 2; }
dir=$(mktemp -d)
trap 'stty echo 2>/dev/null || true; rm -rf "$dir"' EXIT INT TERM
blood build hades.proofs.live_check.main -o "$dir/live-check" >/dev/null
mkdir "$dir/home" "$dir/repo"
export HOME="$dir/home"
git config --global user.name "Live check"
git config --global user.email "live-check@hades.invalid"
git -C "$dir/repo" init -q -b main
git -C "$dir/repo" commit -q --allow-empty -m "start"
if [ -t 0 ]; then
    printf 'API key (not shown): ' >&2
    stty -echo
    read -r key
    stty echo
    echo >&2
else
    read -r key
fi
printf '%s' "$key" | "$dir/live-check" "$1" "$2" "$3" "$dir"
