#!/bin/sh
# Copies Charon to a folder of its own and checks it there, as another project would use it: types, lint, every
# test, the three example programs, and one sign-in between the real programs with curl as the browser.
# It opens no window and touches no Keychain. Ports 4400 and 4401 must be free.
set -eu
here="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
# The folder is kept, so a second run only compiles what changed. It is safe to delete.
work="${CHARON_CHECK:-${TMPDIR:-/tmp}/charon-check}"
bin="$work/.bin"
server=""
trap 'if [ -n "$server" ]; then kill "$server" 2>/dev/null || true; fi' EXIT INT TERM
# The example server needs both. curl ends with 7 only when nothing listens there.
for port in 4400 4401; do
    heard=0; curl -q -s -m 2 -o /dev/null "http://127.0.0.1:$port/" || heard=$?
    if [ "$heard" != 7 ]; then echo "Port $port is taken, so stop whatever uses it and run this again."; exit 1; fi
done
mkdir -p "$bin"
rsync -a --delete --exclude .blood --exclude .bin --exclude package.lock "$here/" "$work/"
cd "$work"
blood pkg lock
blood check
# Lint, the eight test suites and the builds do not depend on each other. Only builds must wait for one another.
pids=""
start() { name="$1"; shift; "$@" >"$bin/$name.log" 2>&1 & pids="$pids $!:$name"; }
build_all() { for program in app server robot; do blood build "charon.example.$program.main" -o "$bin/$program" || return 1; done; }
start lint blood lint core curl crypto api server testing client ui example
start builds build_all
for part in core curl crypto api server testing client ui; do start "$part" blood test "$part"; done
bad=0
for each in $pids; do
    name="${each#*:}"
    if wait "${each%%:*}"; then echo "$name: $(tail -n 1 "$bin/$name.log")"; else bad=1; echo "$name FAILED"; cat "$bin/$name.log"; fi
done
[ "$bad" = 0 ] || exit 1
"$bin/server" &
server=$!
tries=0
until curl -q -s -m 2 -o /dev/null http://127.0.0.1:4400/v1/ways && curl -q -s -m 2 -o /dev/null http://127.0.0.1:4401/; do
    tries=$((tries + 1))
    if [ "$tries" -gt 50 ]; then echo "The example server did not start."; exit 1; fi
    sleep 0.1
done
"$bin/robot"
echo "Charon works on its own."
