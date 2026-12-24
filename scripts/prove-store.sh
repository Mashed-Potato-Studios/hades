#!/bin/sh
# Kills the event writer at random moments and checks that every event it reported survived.
set -eu
rounds=${1:-20}
dir=$(mktemp -d "${TMPDIR:-/tmp}/hades-crash.XXXXXX")
trap 'rm -rf "$dir"' EXIT
blood build hades.proofs.crash_writer.main -o "$dir/writer" >/dev/null
db="$dir/crash.db"
i=0
last=0
while [ "$i" -lt "$rounds" ]; do
    i=$((i + 1))
    "$dir/writer" "$db" > "$dir/acked" 2> "$dir/err" &
    pid=$!
    sleep "0.$((i * 37 % 90 + 10))"
    kill -9 "$pid" 2>/dev/null || { echo "writer died early:"; cat "$dir/err"; exit 1; }
    wait "$pid" 2>/dev/null || true
    # Only complete lines count: the last one may be cut short by the kill.
    acked=$(awk -F: 'END { if (NR) print $2 }' "$dir/acked")
    [ -n "$acked" ] && last=$acked
    # The system sqlite3 reads the file, so Blood's SQLite is not marking its own work.
    check=$(/usr/bin/sqlite3 "$db" 'PRAGMA integrity_check;')
    count=$(/usr/bin/sqlite3 "$db" 'SELECT count(*) FROM events;')
    max=$(/usr/bin/sqlite3 "$db" 'SELECT coalesce(max(seq), 0) FROM events;')
    [ "$check" = ok ] || { echo "round $i: integrity: $check"; exit 1; }
    [ "$count" = "$max" ] || { echo "round $i: gap: count=$count max=$max"; exit 1; }
    [ "$max" -ge "$last" ] || { echo "round $i: lost events: reported=$last stored=$max"; exit 1; }
done
echo "ok: $rounds kills, $max events, none lost"
