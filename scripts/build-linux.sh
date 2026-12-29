#!/bin/sh
# Builds Hades on Linux and packs it: build-linux.sh VERSION COMMIT DAY OUT
# Run it in a checkout made for this, because it writes the version into pkg/app/version.blood.
# scripts/linux-ready.sh brings what the build needs.
set -eu
[ $# = 4 ] || { echo "use: $0 VERSION COMMIT DAY OUT" >&2; exit 64; }
version=$1 commit=$2 day=$3 out=$4
for given in "$version" "$commit" "$day"; do
    case "$given" in "" | *[!0-9A-Za-z.-]*) echo "\"$given\" is not a version, commit or day" >&2; exit 64 ;; esac
done
case "$(uname -m)" in x86_64) system=linux-x64 ;; aarch64) system=linux-arm64 ;; *) echo "no build for $(uname -m)" >&2; exit 1 ;; esac
[ "$(git rev-parse HEAD)" = "$commit" ] || { echo "this checkout is not at $commit" >&2; exit 1; }

file=pkg/app/version.blood
sed -i "s/^pub const VERSION: str = .*/pub const VERSION: str = \"$version\"/; s/^pub const COMMIT: str = .*/pub const COMMIT: str = \"$commit\"/; s/^pub const BUILT: str = .*/pub const BUILT: str = \"$day\"/" "$file"
trap 'git checkout -q -- "$file"' EXIT
rm -rf "$out/hades"
mkdir -p "$out/hades"
blood pkg fetch
blood build hades.app.main.main --release -o "$out/hades/hades"

short=$(printf '%.12s' "$commit")
said=$("$out/hades/hades" --version)
[ "$said" = "Hades $version ($short, $day)" ] || { echo "the program says: $said" >&2; exit 1; }
# Without the drawing library Blood still builds, and the window stays empty.
if grep -aq 'built without the wgpu-native' "$out/hades/hades"; then echo "the drawing library is not in the program; run scripts/linux-ready.sh" >&2; exit 1; fi
# The drawing library belongs into the program, and the system's OpenSSL is looked for when Hades starts.
if ldd "$out/hades/hades" | grep -E 'wgpu|libcrypto|not found'; then echo "the program asks for a library it should not" >&2; exit 1; fi

printf '%s\n' "$version" > "$out/hades/version"
printf '%s\n' "$system" > "$out/hades/system"
cp pkg/release/linux/install.sh pkg/release/linux/hades.desktop pkg/release/linux/wgpu-licences.txt "$out/hades/"
cp LICENSE "$out/hades/LICENSE"
cp site/licences.md "$out/hades/licences.md"
cp pkg/app/icon/hades-512.png "$out/hades/hades.png"
for notice in LICENSE licences.md wgpu-licences.txt; do
    [ -s "$out/hades/$notice" ] || { echo "the notice $notice is missing or empty" >&2; exit 1; }
done
chmod 755 "$out/hades/hades" "$out/hades/install.sh"
name="hades-$version-$system.tar.gz"
tar --owner=0 --group=0 --numeric-owner --sort=name -C "$out" -czf "$out/$name" hades
(cd "$out" && sha256sum "$name")
