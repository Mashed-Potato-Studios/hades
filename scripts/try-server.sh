#!/bin/sh
# Installs the packed server on a clean Debian in Docker and checks what a person would meet: signing in up to
# the provider, limits, backup, restore and an update that fails. It asks nothing of Google or GitHub.
#     scripts/try-server.sh FOLDER/hades-server-arm64
# The other chip's server works too, where Docker can run its programs. Debian itself stays this computer's own.
set -eu
kit="$(cd "${1:?Name the unpacked folder from scripts/build-server.sh.}" && pwd)"
box="hades-try-$$"
trap 'docker rm -f "$box" >/dev/null 2>&1 || true' EXIT INT TERM
docker build -q -t hades-try - >/dev/null <<'D'
FROM debian:13-slim
RUN apt-get update -q && apt-get install -y -q --no-install-recommends systemd systemd-sysv dbus curl ca-certificates >/dev/null
# It would clear what lets this computer run programs for another chip, for all of Docker until it restarts.
RUN ln -s /dev/null /etc/systemd/system/systemd-binfmt.service
CMD ["/sbin/init"]
D
docker run -d --name "$box" --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock -m 1g -v "$kit:/kit:ro" hades-try >/dev/null
sleep 4
docker exec -i "$box" sh -s <<'T'
set -u
bad=0
is() { if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAILED: $1. Wanted $3, got $2"; bad=1; fi; }
A=https://team.localhost
S=0123456789012345678901234567890123456789012
data=/var/lib/hades
call() { curl -q -s -m 10 --cacert /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt --resolve team.localhost:443:127.0.0.1 "$@"; }
code() { call -o /dev/null -w '%{http_code}' "$@"; }
begin() { "$@" -H 'content-type: application/json' -d "{\"way\":\"github\",\"challenge\":\"$S\",\"port\":45001,\"state\":\"$S\",\"device\":\"Sam <b>Mac\"}" $A/v1/attempts; }
cp -r /kit /root/kit; cd /root/kit
apt-get install -y -q caddy python3-minimal >/dev/null 2>&1; systemctl stop caddy
python3 -c 'import socket, time; s = socket.socket(); s.bind(("", 443)); s.listen(); time.sleep(600)' & taken=$!
sleep 1; ./install.sh team.localhost >/tmp/log 2>&1
is "it says so when another program has the port" "$(grep -c 'Another program may be using port' /tmp/log)" 1
kill $taken
./install.sh team.localhost >/tmp/log 2>&1 || { tail -5 /tmp/log; exit 1; }
is "the first run asks for the keys" "$(grep -c 'Now put the keys' /tmp/log)" 1
sed -i 's/_ID=$/_ID=made-up/; s/_SECRET=$/_SECRET=made-up/' $data/keys.env
./install.sh team.localhost >/tmp/log 2>&1 || { tail -5 /tmp/log; exit 1; }
sleep 2
is "it answers over https" "$(code $A/v1/ways)" 200
is "nobody gets past the web server to the program" "$(cat /proc/net/tcp /proc/net/tcp6 | awk '$4 == "0A" && $2 ~ /:1130$/ { print $2 }')" 0100007F:1130
is "plain http leads to https" "$(curl -q -s -o /dev/null -w '%{http_code}' --resolve team.localhost:80:127.0.0.1 http://team.localhost/v1/ways)" 308
is "only the server's own user reads its data" "$(stat -c '%a %U' $data $data/accounts.db $data/keys.env | tr '\n' ' ')" "700 hades 600 hades 600 hades "
go="$(begin call | sed 's/.*"url":"\([^"]*\)".*/\1/')"
is "the page names the device safely" "$(call "$go" | grep -c 'Hades on Sam &lt;b&gt;Mac is asking')" 1
is "another website cannot press the button" "$(code -X POST -H 'Sec-Fetch-Site: cross-site' "$go")" 410
is "the button leads to the provider" "$(call -o /dev/null -w '%{redirect_url}' -X POST -H 'Sec-Fetch-Site: same-origin' "$go" | cut -c1-40)" "https://github.com/login/oauth/authorize"
head -c 100000 /dev/zero | tr '\0' a > /tmp/big
case "$(code --data-binary @/tmp/big $A/v1/attempts)" in 4*|5*) echo "ok: a call that is too big is refused";; *) echo "FAILED: a big call got through"; bad=1;; esac
n=0; for i in $(seq 1 25); do [ "$(begin code -H "X-Forwarded-For: 198.51.100.$i")" = 200 ] && n=$((n + 1)); done
is "made-up addresses do not get around the limit" "$n" 19
systemctl start hades-backup; day="$(date -u +%Y-%m-%d)"
is "the backup is there" "$(sqlite3 /var/backups/hades/accounts-$day.db 'SELECT count(*) FROM attempts')" 20
sqlite3 $data/accounts.db 'DELETE FROM attempts'
hades-restore "$day" >/dev/null; sleep 2
is "the restore brings back what was lost" "$(sqlite3 $data/accounts.db 'SELECT count(*) FROM attempts')" 20
is "it answers after the restore" "$(code $A/v1/ways)" 200
printf '#!/bin/sh\nexit 1\n' > hades-server
./install.sh team.localhost >/tmp/log 2>&1 && { echo "FAILED: a broken update was taken for good"; bad=1; }
is "after a broken update the old program runs" "$(code $A/v1/ways)" 200
systemctl kill -s KILL hades-server; sleep 7
is "it comes back after a crash" "$(code $A/v1/ways)" 200
exit $bad
T
echo "The server works on a clean Debian."
