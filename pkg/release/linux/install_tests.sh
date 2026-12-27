#!/bin/sh
# Tries install.sh in temporary homes with a small script in place of Hades: sh pkg/release/linux/install_tests.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
tried=0
ok() { tried=$((tried + 1)); if ! eval "$2"; then echo "failed: $1"; cat "$root/said" 2>/dev/null; exit 1; fi; }

mkdir -p "$root/tools"
printf '#!/bin/sh\ncase "$1" in -s) echo "${TEST_OS:-Linux}" ;; -m) echo "${TEST_CPU:-x86_64}" ;; esac\n' > "$root/tools/uname"
for one in git bwrap pasta secret-tool; do printf '#!/bin/sh\n' > "$root/tools/$one"; done
chmod 755 "$root"/tools/*

package() {
    mkdir -p "$root/$1/hades"
    printf '#!/bin/sh\necho "Hades %s"\n' "$1" > "$root/$1/hades/hades"
    chmod 755 "$root/$1/hades/hades"
    echo "$1" > "$root/$1/hades/version"
    echo linux-x64 > "$root/$1/hades/system"
    echo picture > "$root/$1/hades/hades.png"
    cp "$here/install.sh" "$here/hades.desktop" "$root/$1/hades/"
}
# run HOME VERSION [remove]
run() { HOME="$1" PATH="$root/tools:/usr/bin:/bin" sh "$root/$2/hades/install.sh" ${3:-} > "$root/said" 2>&1; }

package 0.1.4
package 0.1.5
for name in plain "with a space"; do
    home="$root/$name"
    mkdir -p "$home/.local/share/hades"
    echo mine > "$home/.local/share/hades/hades.db"
    ok "a new home" 'run "$home" 0.1.4'
    ok "it starts" '[ "$("$home/.local/bin/hades")" = "Hades 0.1.4" ]'
    ok "the menu entry has the whole path" 'grep -qxF "Exec=\"$home/.local/bin/hades\"" "$home/.local/share/applications/hades.desktop"'
    ok "the picture" '[ -f "$home/.local/share/icons/hicolor/512x512/apps/hades.png" ]'
    ok "nothing is missing" '! grep -q "also needs" "$root/said"'
    ok "PATH is explained" 'grep -q "not in your PATH" "$root/said"'
    before=$(cd "$home" && find . | sort)
    ok "again" 'run "$home" 0.1.4'
    ok "again changes nothing" '[ "$before" = "$(cd "$home" && find . | sort)" ]'
    ok "a second version" 'run "$home" 0.1.5 && [ "$("$home/.local/bin/hades")" = "Hades 0.1.5" ]'
    ok "from its own place" 'HOME="$home" PATH="$root/tools:/usr/bin:/bin" sh "$home/.local/share/hades-app/0.1.5/install.sh" > "$root/said" 2>&1 && [ "$("$home/.local/bin/hades")" = "Hades 0.1.5" ]'
    ok "remove" 'run "$home" 0.1.5 remove'
    ok "remove leaves only the data" '[ "$(cd "$home" && find . -type f -o -type l)" = ./.local/share/hades/hades.db ]'
    ok "remove twice" 'run "$home" 0.1.5 remove'
done

other="$root/other"
mkdir -p "$other/.local/bin"
echo theirs > "$other/.local/bin/hades"
ok "another program of that name stays" '! run "$other" 0.1.4 && grep -q theirs "$other/.local/bin/hades" && grep -q "does not belong" "$root/said"'
ok "remove leaves it too" 'run "$other" 0.1.4 remove && grep -q theirs "$other/.local/bin/hades"'
ok "another processor" '! TEST_CPU=aarch64 run "$root/arm" 0.1.4 && grep -q "This package is for linux-x64" "$root/said"'
ok "another system" '! TEST_OS=Darwin run "$root/mac" 0.1.4 && grep -q "for Linux" "$root/said"'
rm "$root/tools/pasta"
if [ ! -e /usr/bin/pasta ]; then ok "a missing program is named" 'run "$root/less" 0.1.4 && grep -q "also needs: passt" "$root/said"'; fi
printf '#!/bin/sh\necho "libharfbuzz.so.0: not found" >&2\nexit 127\n' > "$root/0.1.5/hades/hades"
ok "a system that is too old" '! run "$root/old" 0.1.5 && grep -q "libharfbuzz" "$root/said" && [ ! -e "$root/old/.local/bin/hades" ]'
echo "ok: $tried"
