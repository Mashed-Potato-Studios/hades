#!/bin/sh
# Installs or updates the Hades server on Debian 13: sudo ./install.sh team.example.com
set -eu
host="${1:-}"
here="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
bin=/usr/local/bin/hades-server
say() { echo "hades: $*"; }
[ "$(id -u)" = 0 ] || { say "Run this with sudo."; exit 1; }
case "$host" in ''|*[!a-z0-9.-]*) say "Name the server's address in small letters, such as team.example.com."; exit 1;; esac
[ -x "$here/hades-server" ] || { say "The program hades-server is not beside this script."; exit 1; }
if [ -e /etc/caddy/Caddyfile ] && ! grep -q "Hades' install.sh\|The Caddyfile is an easy way" /etc/caddy/Caddyfile; then
    say "/etc/caddy/Caddyfile is somebody else's, so nothing was changed. Move it away first."; exit 1
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q caddy curl sqlite3 ca-certificates
id hades >/dev/null 2>&1 || useradd --system --home-dir /var/lib/hades --shell /usr/sbin/nologin hades
install -d -o hades -g hades -m 700 /var/lib/hades /var/backups/hades
install -d -m 755 /etc/hades
echo "HADES_ADDRESS=https://$host" > /etc/hades/server.env
for f in keys.env people.txt; do
    [ -e "/var/lib/hades/$f" ] || install -o hades -g hades -m 600 "$here/$f" "/var/lib/hades/$f"
done
sed "s/^HADES_HOST /$host /" "$here/Caddyfile" > /etc/caddy/Caddyfile
install -m 755 "$here/hades-backup" "$here/hades-restore" /usr/local/bin/
install -m 644 "$here/hades-server.service" "$here/hades-backup.service" "$here/hades-backup.timer" /etc/systemd/system/
[ ! -e "$bin" ] || cp -p "$bin" "$bin.before"
install -m 755 "$here/hades-server" "$bin.new" && mv "$bin.new" "$bin"
systemctl daemon-reload
systemctl enable -q --now hades-backup.timer
systemctl enable -q caddy
if ! { systemctl reload caddy || systemctl restart caddy; } 2>/dev/null; then
    say "The web server Caddy did not start. Another program may be using port 80 or 443:"
    journalctl -u caddy -n 5 --no-pager -o cat || true; exit 1
fi
systemctl enable -q hades-server
up() { systemctl restart hades-server; for _ in 1 2 3 4 5 6 7 8 9 10; do sleep 1; curl -q -s -f -m 2 -o /dev/null http://127.0.0.1:4400/v1/ways && return 0; done; return 1; }
if ! grep -q '^CHARON_[A-Z]*_ID=.' /var/lib/hades/keys.env; then
    say "Installed. Now put the keys into /var/lib/hades/keys.env and your address into /var/lib/hades/people.txt, then run this again."; exit 0
fi
if up; then say "Running at https://$host."; exit 0; fi
say "The new program did not start:"; journalctl -u hades-server -n 5 --no-pager -o cat || true
if [ -e "$bin.before" ]; then mv "$bin.before" "$bin"; up && say "The one from before is running again."; fi
exit 1
