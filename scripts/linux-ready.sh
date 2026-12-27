#!/bin/sh
# Makes a fresh Ubuntu 24.04 ready to build Hades: linux-ready.sh FOLDER
# As administrator in a container, or on GitHub's own computers through sudo. Everything fetched is compared with its SHA-256.
# Afterwards: . FOLDER/env
set -eu
[ $# = 1 ] || { echo "use: $0 FOLDER" >&2; exit 64; }
mkdir -p "$1"
to=$(cd "$1" && pwd -P)
blood=0.0.21
wgpu=v29.0.1.1
case "$(uname -m)" in
    x86_64) blood_file=blood-$blood-linux-x86_64.tar.gz; wgpu_file=wgpu-linux-x86_64-release.zip
        wgpu_sha=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a; passt_arch=amd64; passt_sha=dfbca023b20c84a3345e36bbbe182c18bf262583d31386fc7e3050a708850f0d; blood_sha=d04da5052614a835d88a8b8f8e6a49d1a0351bdb8d20b0428f71d397247ab53c ;;
    aarch64) blood_file=blood-$blood-linux-arm64.tar.gz; wgpu_file=wgpu-linux-aarch64-release.zip
        wgpu_sha=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a; passt_arch=arm64; passt_sha=0135054dc9ce4509553f25d6dfb8121679b5476a825be5bad0f296bfc092ce87; blood_sha=6b64e1616218c160e4d42788cf559bff881f454b457e60e7df96f60ffa298870 ;;
    *) echo "no build for $(uname -m)" >&2; exit 1 ;;
esac

as_root=
[ "$(id -u)" = 0 ] || as_root=sudo
$as_root apt-get update -q
$as_root env DEBIAN_FRONTEND=noninteractive apt-get install -qy --no-install-recommends ca-certificates curl unzip git make gcc sqlite3 openssl clang-19 lld-19 pkg-config \
    libc6-dev libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libharfbuzz-dev libfontconfig-dev \
    libfreetype-dev libdbus-1-dev libssl-dev wayland-protocols bubblewrap passt libsecret-tools python3

fetch() {
    curl -fsSL --proto '=https' --retry 3 --max-time 600 -o "$to/$2" "$1"
    echo "$3  $to/$2" | sha256sum -c -
}
fetch "https://github.com/anomalyco/blood/releases/download/v$blood/$blood_file" "$blood_file" "$blood_sha"
fetch "https://github.com/gfx-rs/wgpu-native/releases/download/$wgpu/$wgpu_file" "$wgpu_file" "$wgpu_sha"
# Ubuntu 24.04's own passt cannot reach a program that listens on localhost only, which the tests do. Debian 13's can.
passt_file=passt_0.0~git20250503.587980c-2+deb13u1_$passt_arch.deb
fetch "https://snapshot.debian.org/archive/debian/20261201T000000Z/pool/main/p/passt/$passt_file" passt.deb "$passt_sha"
$as_root dpkg -i "$to/passt.deb"
tools="$HOME/.blood/toolchains/v$blood"
mkdir -p "$tools" "$HOME/.blood/bin"
tar -xzf "$to/$blood_file" -C "$tools"
[ -x "$tools/blood" ] || { echo "Blood's archive looks different than expected" >&2; exit 1; }
ln -sfn "toolchains/v$blood" "$HOME/.blood/default"
ln -sfn ../default/blood "$HOME/.blood/bin/blood"
mkdir -p "$to/wgpu"
unzip -qo "$to/$wgpu_file" -d "$to/wgpu"
# Blood looks for the drawing library in /usr/local alone. With only the archive there, it goes into the program.
$as_root cp -R "$to/wgpu/include/." /usr/local/include/
$as_root cp "$to/wgpu/lib/libwgpu_native.a" /usr/local/lib/

# Blood issue 229: its Linux window file needs inline assembly, which Blood switches off.
# Its drawing file uses #embed, which clang knows from version 19 on.
printf '#!/bin/bash\na=(); for x in "$@"; do [ "$x" = -fno-gnu-inline-asm ] || a+=("$x"); done; exec clang-19 "${a[@]}"\n' > "$to/cc"
chmod 755 "$to/cc"
cat > "$to/env" <<END
export PATH="\$HOME/.blood/bin:\$PATH" BLOOD_CC="$to/cc"
END
